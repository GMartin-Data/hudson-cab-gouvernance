# Registre du traitement — données du personnel

Il se remplit en deux temps :

- **Partie 1, jour 1** : l'inventaire des données personnelles des deux fichiers, avant tout chargement ;
- **Partie 2, jour 3** : la fiche de registre, qui s'appuie sur l'inventaire et sur ce que vous avez construit.

---

## Partie 1 — Inventaire des données personnelles (jour 1)

Une donnée personnelle est une information qui se rapporte à une personne identifiée ou identifiable. Trois cas à distinguer :

- **identifiant direct** : la colonne suffit à désigner la personne (un nom, un e-mail) ;
- **identifiant indirect** : la colonne ne suffit pas seule, mais permet d'identifier quelqu'un une fois combinée à d'autres (une date de naissance et un dépôt) ;
- **pas une donnée personnelle** : la colonne ne dit rien d'une personne.

### `drivers.csv` : les colonnes

| Colonne | Exemple de valeur | Donnée personnelle ? (direct, indirect, non) | Valeur du tag `DONNEE_PERSONNELLE` | Qui en a besoin, et pour quoi faire |
|---|---|---|---|---|
| `driver_id` | D0500 | indirect | `identifiant_interne` | tous les rôles métiers (clé de jointure) |
| `first_name` | Luc | direct | `nom` | RH_PAIE: dossier du salarié, RESP_DEPOTs: contact |
| `last_name` | Dupont | direct | `nom` | RH_PAIE: dossier du salarié, RESP_DEPOTs: contact |
| `email` | prenom.nom@domaine.exemple | direct | `email` | RH_PAIE: dossier du salarié, ANALYSTE: aucun besoin |
| `phone` | +1 (917) 555-0000 | direct | `telephone` | RH_PAIE: dossier du salarié, RESP_DEPOT: contacter par téléphone le chauffeur, ANALYSTE: aucun besoin |
| `birth_date` | YYYY-MM-DD | indirect | `date_naissance` | RH_PAIE: dossier du salarié, ANALYSTE: uniquement l'année de naissance
| `tlc_license_number` | 5851973 | direct | `identifiant_officiel` | RH_PAIE: dossier du salarié, ANALYSTE: aucun besoin 
| `depot` | Bronx | indirect | | RH_PAIE: dossier du salarié, RESP_DEPOT: ouvre leurs lignes, ANALYSTE: axe d'analyse
| `hire_date` | YYYY-MM-DD | indirect | | RH_PAIE: dossier du salarié, ANALYSTE |
| `end_date` | YYYY-MM-DD | indirect | | RH_PAIE: dossier du salarié, ANALYSTE |

### `driver_shifts.csv` : les colonnes

| Colonne | Exemple de valeur | Donnée personnelle ? (direct, indirect, non) | Valeur du tag `DONNEE_PERSONNELLE` | Qui en a besoin, et pour quoi faire |
|---|---|---|---|---|
| `shift_id`| S000000 | non | | ANALYSTE |
| `driver_id`| D0500 | indirect | `identifiant_interne` | ANALYSTE |
| `shift_date`| YYYY-MM-DD | non | | ANALYSTE |
| `depot` | Bronx | indirect | | RESP_DEPOT: Ouvre leurs lignes, ANALYSTE: axe d'analyse
| `start_hour`| 10 | non | | RESP_DEPOT: organisation des prises de poste, ANALYSTE |
| `hours_worked`| 7.5 | non | | ANALYSTE |
| `trips_count`| 25 | non | | ANALYSTE |
| `revenue_usd`| 543.21 | non | | RH_PAIE, ANALYSTE |

### Où cette donnée est-elle copiée ?

Pour chaque colonne personnelle : la liste des tables et des vues de l'entrepôt où elle se retrouve, y compris sous une autre forme (colonne renommée, colonne calculée). À compléter au fil des trois jours.

Table déduite des SQL fournis (`snowflake/rh/chargement_rh_2_copier.sql`, `staging/`, `marts/`). Les vues de `STAGING` lisent `RAW` sans rien stocker : ce qui protège `RAW` s'applique à elles. Lignes en gras : colonnes qui n'existent dans aucun fichier.

| Colonne d'origine | Table ou vue | Colonne | Sous quelle forme |
|---|---|---|---|
| `driver_id` (les deux fichiers) | `RAW.DRIVERS`, `RAW.DRIVER_SHIFTS` | `driver_id` | copie fidèle |
| `driver_id` | `STAGING.STG_RH__DRIVERS`, `STAGING.STG_RH__DRIVER_SHIFTS` | `driver_id` | tel quel (vue) |
| `driver_id` | `MARTS.DIM_DRIVER`, `MARTS.MART_DRIVER_MONTHLY` | `driver_id` | tel quel ; clé de jointure entre les deux tables |
| `first_name` | `RAW.DRIVERS`, `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `first_name` | tel quel |
| `last_name` | `RAW.DRIVERS`, `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `last_name` | tel quel |
| **`first_name` + `last_name`** | **`MARTS.MART_DRIVER_MONTHLY`** | **`driver_name`** | **colonne calculée : `first_name \|\| ' ' \|\| last_name` ; une ligne par chauffeur et par mois** |
| `email` | `RAW.DRIVERS` | `email` | copie fidèle |
| `email` | `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `email` | `LOWER(TRIM(email))` : même donnée, normalisée |
| `phone` | `RAW.DRIVERS` | `phone` | copie fidèle |
| `phone` | `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `phone` | `NULLIF(TRIM(phone), '')` : même donnée, vide devient NULL |
| `birth_date` | `RAW.DRIVERS`, `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `birth_date` | tel quel (typée `DATE`) |
| `tlc_license_number` | `RAW.DRIVERS`, `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `tlc_license_number` | tel quel |
| `depot` (chauffeurs) | `RAW.DRIVERS` | `depot` | copie fidèle, casse et espaces d'origine |
| `depot` (chauffeurs) | `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `depot` | `INITCAP(TRIM(depot))` : normalisé |
| `depot` (services) | `RAW.DRIVER_SHIFTS`, `STAGING.STG_RH__DRIVER_SHIFTS`, `MARTS.MART_DRIVER_MONTHLY` | `depot` | copie fidèle, puis normalisé, puis axe d'agrégation |
| `hire_date` | `RAW.DRIVERS`, `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `hire_date` | tel quel |
| `end_date` | `RAW.DRIVERS`, `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `end_date` | tel quel ; vide = en poste |
| **`end_date`** | **`MARTS.DIM_DRIVER`** | **`is_active`** | **colonne calculée : `end_date IS NULL`** |
| **`hire_date` + `end_date`** | **`MARTS.DIM_DRIVER`** | **`tenure_years`** | **colonne calculée : ancienneté en années, `DATEDIFF` jusqu'à `end_date` ou aujourd'hui** |
| `shift_date` | `RAW.DRIVER_SHIFTS`, `STAGING.STG_RH__DRIVER_SHIFTS` | `shift_date` | tel quel |
| `shift_date` | `MARTS.MART_DRIVER_MONTHLY` | `activity_month` | tronquée au mois |
| `hours_worked`, `trips_count`, `revenue_usd` | `RAW.DRIVER_SHIFTS`, `STAGING.STG_RH__DRIVER_SHIFTS` | mêmes noms | tel quel (dédoublonnage par `shift_id` dans la vue) |
| `hours_worked`, `trips_count`, `revenue_usd` | `MARTS.MART_DRIVER_MONTHLY` | `nb_shifts`, `hours_worked`, `trips_count`, `revenue_usd` | sommes par chauffeur, mois et dépôt : activité d'une personne identifiée par `driver_id` |
| `start_hour` | `RAW.DRIVER_SHIFTS`, `STAGING.STG_RH__DRIVER_SHIFTS` | `start_hour` | tel quel ; absente de `MARTS` |
| `shift_id` | `RAW.DRIVER_SHIFTS`, `STAGING.STG_RH__DRIVER_SHIFTS` | `shift_id` | tel quel ; absente de `MARTS` |

Colonnes techniques `_source_file`, `_loaded_at` (`RAW`), renommées `source_file`, `loaded_at` dans `STAGING` : nom du fichier et heure de chargement, pas une donnée personnelle.

### Ce qui a surpris

- **Le prénom est un identifiant direct.** Pris seul il semble anodin ; avec le nom il désigne une personne, et `driver_name` dans `MART_DRIVER_MONTHLY` recolle les deux. Un prénom sans tag aurait laissé l'analyste nommer tout le monde.
- **Aucune colonne du fichier n'est inutile, mais trois n'ont qu'un seul lecteur légitime** : `email`, `tlc_license_number` et la date de naissance complète ne servent qu'au service paie. Elles sont pourtant copiées dans une table (`DIM_DRIVER`) que quatre rôles lisent. La question du jour 2, masquer ou supprimer, part de là.
- **Donnée personnelle et colonne taguée ne se recouvrent pas.** `depot`, `hire_date`, `end_date`, `tenure_years`, `is_active` et les mesures d'activité décrivent une personne sans qu'aucune valeur du tag `DONNEE_PERSONNELLE` ne leur corresponde. Le masquage ne les protège pas ; ce sont le filtrage des lignes et la purge qui le font. Ce « vide » est à dire dans le registre, pas à combler avec des tags hors contrat.
- **La durée de vie des données n'est pas une colonne, c'est une règle.** Quand un chauffeur sort de `DRIVERS` au titre de R1, ses services dans `DRIVER_SHIFTS` et ses lignes mensuelles restent rattachées à un `driver_id` qui ne désigne plus personne dans l'entrepôt. Ce qu'ils deviennent se tranche au jour 3, avec la règle `service_rattache`.

---

## Partie 2 — Fiche de registre (jour 3)

Le registre des activités de traitement décrit ce qu'une organisation fait des données personnelles qu'elle détient. Cette fiche en est une version réduite, limitée à ce qu'un Data Engineer peut renseigner et prouver. La trame complète est celle de la CNIL (lien dans les ressources).

Chaque réponse de la colonne de droite doit pouvoir être vérifiée dans l'entrepôt : indiquez la requête ou le fichier qui le prouve.

### Le traitement

| Rubrique | Réponse |
|---|---|
| Nom du traitement | Gestion du personnel des dépôts : les chauffeurs de Hudson Cab Partners dans l'entrepôt `NYC_TAXI` |
| Finalité : à quoi servent ces données | Tenir le dossier de chaque chauffeur et sa paie (service paie) ; permettre à chaque responsable de dépôt de connaître et de joindre ses chauffeurs ; suivre l'activité mensuelle par chauffeur et par dépôt, sans nommer personne (analyse). Preuve : les descriptions des tables et des colonnes, lisibles dans `GOUVERNANCE.V_CATALOGUE` (`snowflake/rh/catalogue/`) |
| Personnes concernées | Les chauffeurs salariés de Hudson Cab Partners (New York), en poste ou partis depuis moins de 5 ans : 354 personnes au 2026-11-28 (400 dans le fichier reçu, 46 purgées au titre de R1). Preuve : `SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVERS` avec le rôle des outils ; `snowflake/verif/05_verif_purge.sql` |
| Service responsable des données | Hudson Cab Europe (Paris), responsable du traitement (`docs/VEILLE.md`, section 1) ; au quotidien, le service paie, seul rôle métier à tout lire en clair. Dans l'entrepôt, les tables appartiennent au rôle des outils (`TRANSFORMER`) et les règles au rôle `GOUVERNANCE`, qui ne lit pas les données (`docs/ACCES.md`, « Qui possède quoi ») |
| Sous-traitant, hébergement, transferts | Snowflake, sous-traitant, héberge l'entrepôt dans la région AWS de Paris : `SELECT CURRENT_REGION()` rend `AWS_EU_WEST_3`. Ce qui est prouvé est le lieu de stockage, pas l'absence de transfert. Snowflake déclare un sous-traitant ultérieur pour l'hébergement, Amazon Web Services, et des filiales hors d'Europe (États-Unis et Inde notamment) pour le support, sous clauses contractuelles types ; or un accès à distance depuis un pays tiers est un transfert (CEPD, lignes directrices 05/2021, point 16). Les métadonnées (noms d'objets, descriptions, corps des politiques, valeurs écrites dans les requêtes) peuvent être traitées hors de la région : les scripts de ce dépôt n'y écrivent aucune donnée de chauffeur, à une exception près, l'identifiant `D0003` dans les requêtes de `snowflake/verif/04_verif_acces.sql`. Les fichiers viennent de New York : ce flux entrant n'est pas un transfert au sens du chapitre V, qui suppose un exportateur soumis au RGPD et un destinataire dans un pays tiers (mêmes lignes directrices, point 9). Aucun script de ce dépôt n'envoie de donnée hors de l'entrepôt. Documents de Snowflake lus le 2026-11-29 sur des copies archivées : liste des sous-traitants (6 mars 2026), accord de traitement des données (11 janvier 2026) ; page « Metadata fields » de sa documentation, lue en ligne le même jour |

### Les données

Le détail colonne par colonne, et les tables où chaque colonne est copiée, sont dans la partie 1. Le catalogue (`V_CATALOGUE`) fait foi pour `MARTS` : une ligne par colonne, 24 en tout, avec son type et ses tags.

| Catégorie de données | Colonnes concernées | Tables où elles se trouvent |
|---|---|---|
| Identité | `first_name`, `last_name`, `birth_date`, `tlc_license_number`, `driver_id` ; `driver_name` (calculée : prénom et nom) | `RAW.DRIVERS`, `MARTS.DIM_DRIVER` ; `driver_id` aussi dans `RAW.DRIVER_SHIFTS` ; `driver_id` et `driver_name` dans `MARTS.MART_DRIVER_MONTHLY` |
| Coordonnées | `email`, `phone` | `RAW.DRIVERS`, `MARTS.DIM_DRIVER` |
| Vie professionnelle | `depot`, `hire_date`, `end_date` ; `is_active`, `tenure_years` (calculées) ; l'activité : `shift_date`, `start_hour`, `hours_worked`, `trips_count`, `revenue_usd`, puis par mois `activity_month`, `nb_shifts` et les sommes | `RAW.DRIVERS` et `MARTS.DIM_DRIVER` pour le rattachement et les dates ; `RAW.DRIVER_SHIFTS` et `MARTS.MART_DRIVER_MONTHLY` pour l'activité |

Les vues de `STAGING` relisent `RAW` sans rien stocker. Les colonnes d'identité et de coordonnées portent le tag `DONNEE_PERSONNELLE`, 17 colonnes en comptant leurs copies dans `RAW` et `MARTS` (preuve : `snowflake/verif/02_verif_catalogue.sql`, 12 contrôles OK) ; les colonnes de vie professionnelle n'ont pas de valeur de tag prévue par le contrat et ne sont donc pas masquées (voir « Limites connues »).

### Qui y accède

Les rôles métier ne lisent que `MARTS` : ni `RAW` ni `STAGING`. Volumes au 2026-11-28, après la purge.

| Rôle | Ce qu'il voit | Pourquoi il en a besoin | Preuve (requête ou test) |
|---|---|---|---|
| `RH_PAIE` (le service paie) | tous les dépôts (354 chauffeurs), toutes les colonnes en clair | dossier du salarié et paie | `snowflake/verif/04_verif_acces.sql`, section `RH_PAIE` |
| `RESP_DEPOT_QUEENS` | les chauffeurs de Queens seulement (143, et 365 lignes du mart) ; nom, prénom et téléphone en clair ; e-mail réduit à son domaine, licence `*****`, date de naissance `NULL` | organiser le dépôt et joindre ses chauffeurs | `verif/04`, section `RESP_DEPOT_QUEENS` |
| `RESP_DEPOT_BRONX` | les chauffeurs du Bronx seulement (106, et 290 lignes du mart), mêmes colonnes que ci-dessus | le même, pour son dépôt | `verif/04`, section `RESP_DEPOT_BRONX` |
| `ANALYSTE` | tous les dépôts, mais rien qui nomme : nom, prénom, téléphone et licence `*****`, e-mail réduit à son domaine, date de naissance ramenée à l'année ; `driver_id` visible pour compter et joindre | analyser l'activité par dépôt et par ancienneté, sans identifier | `verif/04`, section `ANALYSTE` |
| `TRANSFORMER` (le rôle des outils) | tout, en clair, `RAW` compris | charger, purger, reconstruire `MARTS` : il recopierait des masques s'il en voyait | `verif/04`, section `TRANSFORMER` ; `verif/04` toujours sans KO après les tâches |
| `GOUVERNANCE` | aucune donnée du personnel : aucun `SELECT` sur `RAW` ni `MARTS` | il écrit les tags et les politiques, il n'a pas à lire ce qu'ils protègent | `snowflake/verif/01_verif_gouvernance.sql` (15 contrôles OK) ; lecture refusée dans `verif/04` |
| `ACCOUNTADMIN`, `SYSADMIN` | aucune ligne de `DIM_DRIVER` ni du mart ; dans `RAW`, les lignes avec toutes les colonnes personnelles masquées | administrer le compte, pas lire les données | `verif/04`, sections `ACCOUNTADMIN` et `SYSADMIN` |
| Snowflake (sous-traitant) | héberge les données ; son personnel n'y accède que si le service ou la loi l'exige, selon ses engagements contractuels. Pour les données d'usage (journaux de requêtes, métadonnées), il se déclare lui-même responsable de traitement | exécuter le service | accord de traitement des données et annexe de sécurité de Snowflake, lus le 2026-11-29 sur des copies archivées ; non vérifiable dans l'entrepôt |

Les droits de chaque rôle sont dans `docs/ACCES.md` (partie 1) et testés par `snowflake/verif/03_verif_roles.sql` (15 contrôles OK) ; ce que chaque rôle voit réellement, par `verif/04` (87 contrôles OK).

### Combien de temps

| Règle | Comment elle est appliquée | Preuve |
|---|---|---|
| R1 : suppression 5 ans après la fin du contrat | `snowflake/rh/purge_rh.sql` supprime, dans une seule transaction, les chauffeurs dont `end_date` a 5 ans ou plus, dans `RAW.DRIVERS`, `RAW.DRIVER_SHIFTS`, `MARTS.DIM_DRIVER` et `MARTS.MART_DRIVER_MONTHLY`. La tâche `T_PURGE` la rejoue chaque jour à 6 h (Paris), en tête de chaîne. La chaîne est suspendue depuis le 2026-11-28 pour ne pas consommer de crédits : en service, elle doit être réactivée (`snowflake/rh/taches_rh.sql`). La description de chaque table dit sur quoi repose la durée : pour l'identité, le registre unique du personnel (code du travail français, à confirmer pour des contrats signés à New York) ; pour les services et l'activité mensuelle, elle dit que les textes de la paie ne la fondent pas (`docs/VEILLE.md`, écart 10) | `snowflake/verif/05_verif_purge.sql` : 10 contrôles OK, plus aucun chauffeur échu dans les quatre tables ; 46 chauffeurs purgés le 2026-11-28, prochaine échéance le 2028-01-11 |
| R2 : pas de restauration au-delà de 1 jour | `snowflake/rh/conservation_rh.sql` pose `DATA_RETENTION_TIME_IN_DAYS = 1` sur chacune des quatre tables, au niveau de la table et non par héritage du compte | `snowflake/verif/06_verif_conservation.sql` : 6 contrôles OK, et la lecture `AT(OFFSET => -172800)`, soit 2 jours en arrière, refusée sur les quatre tables ; `SHOW PARAMETERS LIKE 'DATA_RETENTION_TIME_IN_DAYS' IN TABLE …` : `value = 1`, `level = TABLE` |
| R3 : pas de fichier sur le stage | `COPY INTO … PURGE = TRUE` retire le fichier du stage une fois chargé (`snowflake/rh/chargement_rh_2_copier.sql`) | `LIST @NYC_TAXI.RAW.RH_STAGE` ne rend rien ; contrôlé par `verif/06` |

Délai réel entre l'exécution de la purge et la disparition définitive d'une donnée dans Snowflake, en tenant compte de Time Travel et de Fail-safe : **8 jours**. Pendant 1 jour, le rôle des outils peut encore relire la ligne par Time Travel (constaté le 2026-11-28 : les 46 chauffeurs purgés étaient relisibles juste après la purge). Viennent ensuite 7 jours de Fail-safe, pendant lesquels seul le support de Snowflake peut restaurer : ce délai ne se lit pas et ne se raccourcit pas sur une table permanente.

### Comment on le contrôle

| Question | Réponse | Preuve |
|---|---|---|
| Peut-on dire qui a lu ces données la semaine dernière ? | Oui : `snowflake/gouvernance/06_audit.sql` donne, pour `DIM_DRIVER` sur sept jours, l'utilisateur, le rôle, le type de requête et les colonnes lues (`ACCESS_HISTORY` jointe à `QUERY_HISTORY`). Il dit qui a interrogé la table, pas ce que les politiques lui ont montré ; une lecture refusée n'y figure pas ; l'historique peut avoir jusqu'à 3 heures de retard. L'audit se lance à la demande, par `ACCOUNTADMIN` | `snowflake/verif/10_verif_audit.sql` : 7 contrôles OK ; `docs/capture_audit.png` : le 2026-11-28, les quatre rôles métier, le rôle des outils, et les deux rôles d'administration sur la seule colonne `depot` |
| Sait-on quand une donnée est fausse ? | En partie. Quatre règles du contrat sont mesurées dans `RAW` à chaque exécution de la chaîne et enregistrées dans `GOUVERNANCE.QUALITE_RESULTATS` : 4 licences en double, 25 services sans chauffeur connu, 18 services en double, 7 e-mails sans `@`. La règle `service_rattache` est bloquante au-delà de 50 : `MARTS` n'est alors pas reconstruit. Les anomalies sont mesurées, pas corrigées, et personne n'est prévenu : il faut lire la table. Les quatre autres règles du contrat ne sont pas en place | `snowflake/verif/08_verif_taches.sql` : 12 contrôles OK ; `snowflake/verif/09_preuve_blocage.sql` : blocage prouvé (7 contrôles OK) ; `docs/capture_qualite_resultats.png` |
| Que se passe-t-il si le rôle des outils est compromis ? | Tout le fichier est exposé : `TRANSFORMER` lit `RAW` et `MARTS` en clair, c'est la contrepartie d'un pipeline qui fonctionne. Propriétaire des tables, il peut aussi supprimer ou modifier des lignes, allonger la rétention, et retirer le tag `DONNEE_PERSONNELLE` d'une colonne, ce qui fait tomber son masque pour tous les lecteurs (il a `APPLY` sur le tag pour tenir le catalogue). Il ne peut pas modifier les politiques ni `ACCES_DEPOT`, qui appartiennent à `GOUVERNANCE`. On le saurait après coup : l'audit nomme l'utilisateur et le rôle, et `verif/02` et `verif/04` passent au rouge si un tag ou un masque a disparu. On répare en retirant la clé de l'utilisateur, puis en rejouant le catalogue et les scripts `03` et `04`, tous rejouables ; une ligne supprimée ne se restaure que pendant 1 jour, c'est le prix de R2 | `docs/ACCES.md`, « Qui fait quoi » et « Ce que cette carte permet à un rôle de défaire » ; `SHOW GRANTS TO ROLE TRANSFORMER` ; `verif/02`, `verif/04` |

### Limites connues

- **R1 ne borne pas les données d'activité.** La durée compte depuis la fin du contrat : les services d'un chauffeur en poste se gardent sans limite, alors que les textes de la paie comptent par document (`docs/VEILLE.md`, écart 10). Les 25 services dont le chauffeur est inconnu n'ont, eux, aucune échéance (écart 11).
- **Pas d'archivage intermédiaire.** Un chauffeur parti reste cinq ans dans les tables actives, lisible par la paie et par le responsable de son dépôt comme un chauffeur en poste (`docs/VEILLE.md`, fiche 1).
- **Les colonnes de vie professionnelle ne sont pas masquées.** `depot`, `hire_date`, `end_date`, `is_active`, `tenure_years` et l'activité n'ont pas de valeur dans le tag du contrat : l'analyste les lit en clair, à côté d'un `driver_id` visible. Leur protection tient à l'accès par ligne et à la purge.
- **Les rôles d'administration peuvent contourner les règles.** `SYSADMIN` et `ACCOUNTADMIN` héritent du rôle des outils : un `USE ROLE TRANSFORMER` leur ouvre tout. L'audit le montre après coup, rien ne l'empêche, et aucune alerte n'est envoyée.
- **L'information des chauffeurs ne se vérifie pas dans l'entrepôt.** Le responsable du traitement doit informer les personnes dont il reçoit les données sans les avoir collectées lui-même (RGPD, art. 14) ; aucune table ne dit si c'est fait (`docs/VEILLE.md`, section 5, question 8).
- **Aucune analyse d'impact n'est versée au dossier.** L'entrepôt suit l'activité de chaque chauffeur, service par service, pour 290 personnes en poste ; la question de savoir si le RGPD en demande une (art. 35) est posée, pas tranchée (`docs/VEILLE.md`, section 5, question 9).
- **La purge fait confiance au fichier.** Une `end_date` fausse déclenche une purge à tort ou l'empêche, et quatre des huit règles de qualité du contrat, dont `dates_coherentes`, ne sont pas mesurées.
