-- =====================================================================
-- catalogue_mart_driver_monthly.sql — fiche de catalogue de MARTS.MART_DRIVER_MONTHLY : description de la table et de
-- ses 8 colonnes, tags SENSIBILITE et DUREE_CONSERVATION sur la table, DONNEE_PERSONNELLE sur ses deux colonnes
-- personnelles (driver_id, et driver_name, nom complet calculé à partir de DIM_DRIVER).
-- Le guide ne demandait qu'une fiche courte ; les colonnes sont décrites parce que les rôles métier lisent cette table
-- et son catalogue (GOUVERNANCE.V_CATALOGUE).
-- Rôle : TRANSFORMER, propriétaire de la table. Rejouable : COMMENT et SET TAG remplacent la valeur précédente.
-- Descriptions et tags survivent au pipeline parce que mart_driver_monthly.sql remplit la table par INSERT OVERWRITE
-- sans la recréer.
-- C'est bon quand : la première requête finale n'affiche aucune colonne sans description ; la seconde affiche 2 lignes
-- level = COLUMN (driver_id, driver_name : DONNEE_PERSONNELLE), puis les 2 tags de table hérités par chacune des
-- 8 colonnes (level = TABLE).
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE TRANSFORMER;
USE WAREHOUSE NYC_TAXI_WH;

-- 1. La table
COMMENT ON TABLE NYC_TAXI.MARTS.MART_DRIVER_MONTHLY IS
  'Activité mensuelle de chaque chauffeur : 1 ligne = 1 chauffeur x 1 mois x 1 dépôt (914 lignes), avec le nombre de services, les heures, les courses et la recette. Source : STAGING.STG_RH__DRIVER_SHIFTS agrégée, jointe à DIM_DRIVER pour le nom complet. Reconstruite à chaque exécution de mart_driver_monthly.sql (INSERT OVERWRITE). Contient un nom en clair (driver_name) : si DIM_DRIVER est masquée pour le rôle qui reconstruit, cette colonne se remplit de valeurs masquées sans erreur. Conservation : 5 ans après la fin du contrat (R1), durée fixée par le contrat de gouvernance. Pour l''activité, les textes de la paie ne la fondent pas : un bulletin se garde 5 ans, sans point de départ dans le texte (code du travail, L. 3243-4), une pièce de calcul des cotisations au moins 6 ans à compter de sa date (code de la sécurité sociale, L. 243-16) ; aucun des deux ne compte depuis la fin du contrat. Écart signalé dans le README ; textes de droit français, à confirmer pour des contrats signés à New York. Responsable : équipe data de Hudson Cab Europe.';

-- 2. Les colonnes
COMMENT ON COLUMN NYC_TAXI.MARTS.MART_DRIVER_MONTHLY.activity_month IS 'Mois d''activité, ramené au premier jour du mois (DATE_TRUNC(''month'', shift_date)).';
COMMENT ON COLUMN NYC_TAXI.MARTS.MART_DRIVER_MONTHLY.driver_id      IS 'Identifiant interne du chauffeur (lettre D puis quatre chiffres), tel qu''il figure sur ses services. Clé de jointure avec DIM_DRIVER ; visible de tous les rôles métier, pour compter et joindre sans nommer.';
COMMENT ON COLUMN NYC_TAXI.MARTS.MART_DRIVER_MONTHLY.driver_name    IS 'Prénom et nom du chauffeur, recopiés de DIM_DRIVER au moment de la reconstruction. Colonne calculée à partir de données personnelles, masquée comme un nom. NULL quand le service porte un identifiant absent de DIM_DRIVER (règle de qualité service_rattache).';
COMMENT ON COLUMN NYC_TAXI.MARTS.MART_DRIVER_MONTHLY.depot          IS 'Dépôt où les services ont été faits, normalisé (Bronx, Brooklyn ou Queens, INITCAP(TRIM(depot))). C''est le dépôt du service, pas le dépôt de rattachement du chauffeur (DIM_DRIVER.depot). Colonne de filtrage de l''accès par ligne. Donnée personnelle indirecte, hors du vocabulaire du tag.';
COMMENT ON COLUMN NYC_TAXI.MARTS.MART_DRIVER_MONTHLY.nb_shifts      IS 'Nombre de services (prises de poste) du chauffeur dans le mois et le dépôt, doublons d''identifiant de service retirés. Activité d''une personne identifiée par driver_id.';
COMMENT ON COLUMN NYC_TAXI.MARTS.MART_DRIVER_MONTHLY.hours_worked   IS 'Heures travaillées dans le mois et le dépôt, somme arrondie au dixième d''heure. Activité d''une personne identifiée par driver_id.';
COMMENT ON COLUMN NYC_TAXI.MARTS.MART_DRIVER_MONTHLY.trips_count    IS 'Nombre de courses dans le mois et le dépôt, somme des courses de chaque service. Activité d''une personne identifiée par driver_id.';
COMMENT ON COLUMN NYC_TAXI.MARTS.MART_DRIVER_MONTHLY.revenue_usd    IS 'Recette du mois dans le dépôt, en dollars américains, somme arrondie au centime. Activité d''une personne identifiée par driver_id.';

-- 3. Les tags de table (les colonnes en héritent)
ALTER TABLE NYC_TAXI.MARTS.MART_DRIVER_MONTHLY SET TAG
  NYC_TAXI.GOUVERNANCE.SENSIBILITE        = 'confidentiel',
  NYC_TAXI.GOUVERNANCE.DUREE_CONSERVATION = '5 ans après la fin du contrat du chauffeur (R1)';

-- 4. Le tag DONNEE_PERSONNELLE sur les colonnes qui renvoient à une personne
ALTER TABLE NYC_TAXI.MARTS.MART_DRIVER_MONTHLY MODIFY COLUMN driver_id   SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'identifiant_interne';
ALTER TABLE NYC_TAXI.MARTS.MART_DRIVER_MONTHLY MODIFY COLUMN driver_name SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'nom';
-- depot : personnelle indirecte selon l'inventaire, hors du vocabulaire du tag ; sert au filtrage par ligne (jour 2).
-- nb_shifts, hours_worked, trips_count, revenue_usd : l'activité d'une personne identifiée par driver_id, protégée par la table.

-- 5. Vérifier : aucune colonne sans description
SELECT column_name, comment
FROM NYC_TAXI.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'MARTS' AND table_name = 'MART_DRIVER_MONTHLY' AND (comment IS NULL OR comment = '')
ORDER BY ordinal_position;

-- Vérifier : 2 lignes level = COLUMN (les tags posés sur driver_id et driver_name), puis, pour chaque colonne,
-- les 2 tags de table dont elle hérite (level = TABLE, apply_method = INHERITED)
SELECT level, apply_method, column_name, tag_name, tag_value
FROM TABLE(NYC_TAXI.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('NYC_TAXI.MARTS.MART_DRIVER_MONTHLY', 'table'))
ORDER BY level, column_name, tag_name;
