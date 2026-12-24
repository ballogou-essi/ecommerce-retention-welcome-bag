create database if not exists ECOMMERCE;
create if not exists schema ECOMMERCE_SCH;
use schema ecommerce_sch;
CREATE OR REPLACE TABLE VENTES_BRUTES (
    InvoiceNo   VARCHAR,
    StockCode   VARCHAR,
    Description VARCHAR,
    Quantity    INTEGER,
    InvoiceDate TIMESTAMP,
    UnitPrice   NUMBER(10,3),
    CustomerID  VARCHAR,
    Country     VARCHAR
);

select count(*) from ventes_brutes;
select * from ventes_brutes;

--  I-/ Création d'une vue
CREATE OR REPLACE VIEW VENTES_PROPRES AS
SELECT
    InvoiceNo,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    UnitPrice,
    TRY_TO_NUMBER(CustomerID) AS CustomerID,
    Country,
    Quantity * UnitPrice AS CA
FROM VENTES_BRUTES
WHERE InvoiceNo NOT LIKE 'C%'      -- pas les annulations
  AND Quantity > 0                 -- pas les retours
  AND UnitPrice > 0                -- pas les prix nuls ou négatifs
  AND TRY_TO_NUMBER(CustomerID) IS NOT NULL;  -- client identifié

-- II-/ LES KPI 

-- INDICATEUR 1 : Nbre ou pctage de client par nbre de commande
-- Question : quel pourcentage de clients a passé 1 commande, 2 commandes… ou plus de 10 ?
-- Utilité : voir combien de clients ne reviennent jamais (cible du Welcome Bag) et combien atteignent 10 commandes (palier de fidélité).
create or replace view COMMANDES as
SELECT 
    InvoiceNo, -- commande
    CustomerID, -- client
    MIN(InvoiceDate) as DATE_COMMANDE,
from ventes_propres
group by InvoiceNo, CustomerID;

-- 2. Vue 2 : Création de l'indicateur 1
create or replace view INDIC_DISTRIBUTION as
with par_client as (
     -- nb de commande par client d'abord
    select CustomerID, count(*) as NB_COMMANDES
    from commandes
    group by customerid
)
select
    LEAST(NB_COMMANDES, 11) AS Tranche, -- si le client a 40 commande, on met un tranche de 11 commande.
    count(*) as NB_CLIENTS,
    ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS PCT_CLIENTS
FROM par_client
GROUP BY Tranche;

-- Vérifications
SELECT COUNT(*) AS NB_LIGNES, COUNT(DISTINCT InvoiceNo) AS NB_FACTURES FROM COMMANDES;
SELECT SUM(NB_CLIENTS) AS TOTAL_CLIENTS, SUM(PCT_CLIENTS) AS TOTAL_PCT FROM INDIC_DISTRIBUTION;

-- INDICATEUR 2 : la rétention par rang de commande
-- Question : parmi les clients qui ont passé leur commande n° n, quel pourcentage en passe une autre ?
-- Utilité : voir à quel achat on perd le plus de clients et à partir duquel ils reviennent plus facilement.
-- Le rang est le numéro d'ordre d'une commande chez un client : 1re, 2e, 3e…

-- Vue 1 : numéroter les commandes de chaque client
CREATE OR REPLACE VIEW COMMANDES_RANG AS
SELECT
    InvoiceNo,                          -- identifiant unique
    CustomerID,
    DATE_COMMANDE,
    ROW_NUMBER() OVER (
        PARTITION BY CustomerID         -- recommencer à 1 pour chaque client
        ORDER BY DATE_COMMANDE, InvoiceNo
    ) AS Rang
FROM COMMANDES;

-- Vue 2 : l'indicateur (Rang = identifiant unique)
CREATE OR REPLACE VIEW INDIC_RETENTION AS
WITH par_rang AS (
    SELECT Rang, COUNT(*) AS NB_CLIENTS  -- clients ayant atteint ce rang
    FROM COMMANDES_RANG
    GROUP BY Rang
)
SELECT
    Rang,
    NB_CLIENTS,
    LEAD(NB_CLIENTS) OVER (ORDER BY Rang) AS NB_CLIENTS_SUIVANT,
    ROUND(100 * LEAD(NB_CLIENTS) OVER (ORDER BY Rang) / NB_CLIENTS, 1)
        AS PCT_PASSENT_AU_SUIVANT
FROM par_rang;

-- Afficher les 15 premiers rangs
SELECT * FROM INDIC_RETENTION
WHERE Rang <= 15
ORDER BY Rang;

-- vérification
SELECT SUM(NB_CLIENTS) AS TOTAL_COMMANDES FROM INDIC_RETENTION;

-- INDICATEUR 3 : le délai entre deux commandes
-- 1. L'objectif : combien de jours s'écoulent avant la commande suivante, selon le rang ?
-- Utilité : choisir la durée de validité des bons du Welcome Bag.

-- Vue 1 : le délai depuis la commande précédente
CREATE OR REPLACE VIEW DELAIS AS
SELECT
    InvoiceNo,                           -- identifiant unique
    CustomerID,
    Rang,
    DATE_COMMANDE,
    DATEDIFF(
        'day',
        LAG(DATE_COMMANDE) OVER (PARTITION BY CustomerID ORDER BY Rang),
        DATE_COMMANDE
    ) AS DELAI_JOURS
FROM COMMANDES_RANG;

-- Vue 2 : l'indicateur (Rang = identifiant unique)
CREATE OR REPLACE VIEW INDIC_DELAI AS
SELECT
    Rang,
    COUNT(*) AS NB_COMMANDES,
    ROUND(AVG(DELAI_JOURS), 1) AS DELAI_MOYEN,
    MEDIAN(DELAI_JOURS) AS DELAI_MEDIAN,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY DELAI_JOURS) AS DELAI_75
FROM DELAIS
WHERE Rang > 1                           -- la 1re commande n'a pas de précédente
GROUP BY Rang;

SELECT * FROM INDIC_DELAI
WHERE Rang <= 15
ORDER BY Rang;

--- vérification
SELECT SUM(NB_COMMANDES) AS Total FROM INDIC_DELAI;
SELECT MIN(DELAI_JOURS) AS DELAI_MIN, MAX(DELAI_JOURS) AS DELAI_MAX FROM DELAIS;

-- INDICATEUR 4 : les nouveaux clients par mois
-- Vue (MOIS = identifiant unique)
-- Question : combien de clients passent leur première commande chaque mois ?
-- Utilité : estimer combien de clients recevraient le Welcome Bag chaque mois, donc son coût.
CREATE OR REPLACE VIEW INDIC_NOUVEAUX_CLIENTS AS
SELECT
    DATE_TRUNC('month', DATE_COMMANDE)::DATE AS MOIS,
    COUNT(*) AS NB_NOUVEAUX_CLIENTS
FROM COMMANDES_RANG
WHERE Rang = 1                       -- seulement la première commande
GROUP BY MOIS;

SELECT * FROM INDIC_NOUVEAUX_CLIENTS
ORDER BY MOIS;

--- vérification
SELECT SUM(NB_NOUVEAUX_CLIENTS) AS TOTAL_CLIENTS, COUNT(*) AS NB_MOIS
FROM INDIC_NOUVEAUX_CLIENTS;



--#############################################################
-- EXPORT 1
--#############################################################
SELECT * FROM INDIC_DISTRIBUTION ORDER BY Tranche;

-- EXPORT 2
SELECT * FROM INDIC_RETENTION ORDER BY Rang;

-- EXPORT 3
SELECT * FROM INDIC_DELAI ORDER BY Rang;

-- EXPORT 4
SELECT * FROM INDIC_NOUVEAUX_CLIENTS ORDER BY MOIS;