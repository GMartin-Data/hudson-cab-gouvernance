-- =====================================================================
-- 10_verif_audit.sql — le test de gouvernance/06_audit.sql, écrit avant lui (jour 3, étape 8).
-- Ce qui doit être vrai, sur les sept derniers jours, dans SNOWFLAKE.ACCOUNT_USAGE.ACCESS_HISTORY :
--   chaque rôle métier de la matrice a lu DIM_DRIVER, et le rôle des outils aussi (le pipeline la relit) ;
--   GOUVERNANCE n'y figure pas : ses lectures sont refusées, et une requête refusée ne laisse pas de trace d'accès ;
--   aucun rôle inattendu : ACCOUNTADMIN et SYSADMIN y figurent parce que verif/04 lit avec eux pour prouver qu'ils
--   ne voient aucune ligne (une lecture tracée n'est pas une donnée vue) ;
--   chaque lecture retrouve son rôle dans QUERY_HISTORY (la jointure sur query_id ne perd rien) ;
--   seul le rôle des outils lit DIM_DRIVER dans une requête qui écrit (INSERT, DELETE), et le compte SYSTEM, qui
--   exécute les tâches, n'agit qu'avec lui.
-- 06_audit.sql ne crée rien : ce test ne passe pas du rouge au vert avec lui. Il dit ce que l'audit doit montrer,
-- et il devient rouge si un rôle inattendu lit la table ou si la jointure perd le rôle.
-- Rôle : ACCOUNTADMIN (lecture de SNOWFLAKE.ACCOUNT_USAGE ; il ne lit pas DIM_DRIVER).
-- Rejouable, mais il dépend de l'activité récente : si aucun rôle métier n'a lu la table depuis sept jours, les deux
-- premières lignes sont KO. Rejouer alors verif/04 (il lit avec chaque rôle) et attendre : ACCESS_HISTORY a jusqu'à
-- 3 heures de retard.
-- C'est bon quand : aucun KO dans la sortie, aucune erreur :
--   snow sql -c hudson_cab --filename snowflake/verif/10_verif_audit.sql | grep -c ' KO '   → 0
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NYC_TAXI_WH;

WITH acces AS (                                   -- une ligne par requête qui a lu DIM_DRIVER, directement ou non
    SELECT DISTINCT ah.query_id, ah.user_name
    FROM SNOWFLAKE.ACCOUNT_USAGE.ACCESS_HISTORY ah,
         LATERAL FLATTEN(input => ah.base_objects_accessed) obj
    WHERE obj.value:objectName::STRING = 'NYC_TAXI.MARTS.DIM_DRIVER'
      AND ah.query_start_time >= DATEADD(day, -7, CURRENT_TIMESTAMP())
),
lectures AS (                                     -- LEFT JOIN : une lecture sans ligne dans QUERY_HISTORY reste visible
    SELECT a.query_id, a.user_name, qh.role_name, qh.query_type
    FROM acces a
    LEFT JOIN SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY qh ON qh.query_id = a.query_id
),
attendu AS (
    SELECT 'Audit : les 4 rôles métier ont chacun lu DIM_DRIVER sur sept jours' AS verification, 4 AS attendu,
           (SELECT COUNT(DISTINCT role_name) FROM lectures
            WHERE role_name IN ('ANALYSTE', 'RH_PAIE', 'RESP_DEPOT_QUEENS', 'RESP_DEPOT_BRONX')) AS obtenu
    UNION ALL
    SELECT 'Audit : le rôle des outils a lu DIM_DRIVER (le pipeline la relit)', 1,
           (SELECT COUNT(DISTINCT role_name) FROM lectures WHERE role_name = 'TRANSFORMER')
    UNION ALL
    SELECT 'Audit : GOUVERNANCE n''a aucune lecture (refusée, donc sans trace d''accès)', 0,
           (SELECT COUNT(*) FROM lectures WHERE role_name = 'GOUVERNANCE')
    UNION ALL
    SELECT 'Audit : aucun rôle hors des 4 métiers, de TRANSFORMER, d''ACCOUNTADMIN et de SYSADMIN', 0,
           (SELECT COUNT(DISTINCT role_name) FROM lectures
            WHERE role_name NOT IN ('ANALYSTE', 'RH_PAIE', 'RESP_DEPOT_QUEENS', 'RESP_DEPOT_BRONX',
                                    'TRANSFORMER', 'ACCOUNTADMIN', 'SYSADMIN'))
    UNION ALL
    SELECT 'Audit : chaque lecture retrouve son rôle dans QUERY_HISTORY', 0,
           (SELECT COUNT(*) FROM lectures WHERE role_name IS NULL)
    UNION ALL
    SELECT 'Audit : seul TRANSFORMER lit DIM_DRIVER dans une requête qui écrit', 0,
           (SELECT COUNT(*) FROM lectures WHERE query_type <> 'SELECT' AND role_name <> 'TRANSFORMER')
    UNION ALL
    SELECT 'Audit : les lectures viennent de l''utilisateur du brief ou de SYSTEM (les tâches), et SYSTEM n''agit qu''avec TRANSFORMER', 0,
           (SELECT COUNT(*) FROM lectures
            WHERE user_name NOT IN (CURRENT_USER(), 'SYSTEM')
               OR (user_name = 'SYSTEM' AND role_name IS DISTINCT FROM 'TRANSFORMER'))
)
SELECT verification, attendu, obtenu,
       IFF(obtenu = attendu, 'OK', 'KO') AS statut
FROM attendu
ORDER BY statut, verification;   -- 'KO' < 'OK' : les échecs d'abord
