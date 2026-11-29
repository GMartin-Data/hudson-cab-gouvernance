-- =====================================================================
-- 06_audit.sql — l'audit : qui a lu NYC_TAXI.MARTS.DIM_DRIVER ces sept derniers jours, avec quel rôle, et
-- quelles colonnes (jour 3, étape 8).
-- SNOWFLAKE.ACCOUNT_USAGE.ACCESS_HISTORY enregistre, pour chaque requête aboutie, l'utilisateur et les objets lus,
-- colonnes comprises, mais pas le rôle : le rôle actif est dans QUERY_HISTORY, joint sur query_id.
-- base_objects_accessed (et non direct_objects_accessed) : la table est comptée même quand elle est lue à travers
-- une vue. Une requête refusée n'y figure pas ; une requête qui n'a vu que des masques ou aucune ligne y figure :
-- l'audit dit qui a interrogé la table, pas ce que la politique lui a montré (cela, c'est verif/04).
-- Rôle : ACCOUNTADMIN (seul rôle du brief à lire SNOWFLAKE.ACCOUNT_USAGE ; il ne lit pas DIM_DRIVER).
-- Rejouable : le script ne crée et ne modifie rien, hors le fuseau de sa propre session.
-- Retard : ACCESS_HISTORY a jusqu'à 3 heures de retard, les lectures de la dernière heure peuvent manquer.
-- C'est bon quand : la requête finale nomme au moins les 4 rôles métier et TRANSFORMER, aucun rôle vide ;
-- puis snowflake/verif/10_verif_audit.sql sans KO.
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NYC_TAXI_WH;

-- Les heures s'affichent à l'heure de Paris, où se trouve le responsable du traitement.
ALTER SESSION SET TIMEZONE = 'Europe/Paris';

-- ===================================================================== 1. Les colonnes lues, par rôle
WITH lectures AS (
    SELECT ah.query_id, obj.value:columns AS colonnes
    FROM SNOWFLAKE.ACCOUNT_USAGE.ACCESS_HISTORY ah,
         LATERAL FLATTEN(input => ah.base_objects_accessed) obj        -- une ligne par objet lu
    WHERE obj.value:objectName::STRING = 'NYC_TAXI.MARTS.DIM_DRIVER'
      AND ah.query_start_time >= DATEADD(day, -7, CURRENT_TIMESTAMP())
)
SELECT qh.role_name AS role,
       COUNT(DISTINCT col.value:columnName::STRING) AS nb_colonnes,
       LISTAGG(DISTINCT LOWER(col.value:columnName::STRING), ', ')
           WITHIN GROUP (ORDER BY LOWER(col.value:columnName::STRING)) AS colonnes_lues
FROM lectures l
-- LEFT JOIN, comme dans la requête 2 : une lecture sans ligne dans QUERY_HISTORY reste comptée, sous un rôle vide.
LEFT JOIN SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY qh ON qh.query_id = l.query_id,
     LATERAL FLATTEN(input => l.colonnes) col                          -- une ligne par colonne lue
GROUP BY qh.role_name
ORDER BY role;

-- ===================================================================== 2. Qui a lu, avec quel rôle
-- LEFT JOIN : une lecture sans ligne dans QUERY_HISTORY apparaîtrait avec un rôle vide au lieu de disparaître.
-- SYSTEM est le compte qui exécute les tâches planifiées, avec le rôle de leur propriétaire.
-- L'identifiant de la personne qui lance l'audit est remplacé par un libellé : le dépôt et ses captures sont
-- publics. Tout autre utilisateur apparaît sous son nom.
WITH lectures AS (
    SELECT ah.query_id, ah.user_name, ah.query_start_time
    FROM SNOWFLAKE.ACCOUNT_USAGE.ACCESS_HISTORY ah,
         LATERAL FLATTEN(input => ah.base_objects_accessed) obj
    WHERE obj.value:objectName::STRING = 'NYC_TAXI.MARTS.DIM_DRIVER'
      AND ah.query_start_time >= DATEADD(day, -7, CURRENT_TIMESTAMP())
)
SELECT IFF(l.user_name = CURRENT_USER(), 'utilisateur courant', l.user_name) AS utilisateur,
       qh.role_name AS role,
       qh.query_type AS type_requete,
       COUNT(DISTINCT l.query_id) AS nb_requetes,
       COUNT(DISTINCT TO_DATE(l.query_start_time)) AS nb_jours,
       TO_CHAR(MIN(l.query_start_time), 'YYYY-MM-DD HH24:MI') AS premiere_lecture,
       TO_CHAR(MAX(l.query_start_time), 'YYYY-MM-DD HH24:MI') AS derniere_lecture
FROM lectures l
LEFT JOIN SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY qh ON qh.query_id = l.query_id
GROUP BY ALL
ORDER BY role, utilisateur, type_requete;
