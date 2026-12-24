# E-commerce : optimisation du réachat et de la rétention client

**Welcome Bag ou programme de fidélité ?** Analyse de données et simulation de rentabilité pour choisir l'offre à tester en priorité.
> Ce projet utilise le même jeu de données que [Analyse de la performance commerciale et segmentation client](https://github.com/ballogou-essi/Ecommerce-performance-analysis). Ce dépôt traite une autre question : le choix d'une offre de réachat

## Contexte

Un site e-commerce veut augmenter son chiffre d'affaires et hésite entre deux actions :

- **Welcome Bag :** deux bons d'achat offerts dès la première commande, pour faire revenir le client (2e et 3e achat).
- **Programme de fidélité :** deux produits offerts toutes les 10 commandes.

Le projet adopte le rôle d'un consultant data : mesurer le comportement de réachat, chiffrer les deux offres, puis recommander l'une d'elles avec un protocole de test.

Les données sont publiques (UCI Online Retail). Il s'agit d'un projet personnel : les hypothèses financières sont supposées, non mesurées.

## Résultat principal

**Recommandation : déployer le Welcome Bag en test A/B.** Il agit là où l'on perd le plus de clients et il est le plus rentable dans 2 scénarios sur 3.

| Constat (4 338 clients, 18 532 commandes) | Valeur |
|---|---|
| Clients qui ne commandent qu'une fois | 34,4 % (1 493) |
| Passage de la 1re à la 2e commande | 65,6 % |
| Clients qui atteignent 10 commandes | 9,0 % (391) |
| Délai médian avant la 2e commande | 50 jours |
| Nouveaux clients par mois (hors décembre 2010 et 2011) | environ 310 |

Marge nette simulée sur un mois de nouveaux clients :

| | Prudent | Central | Optimiste |
|---|---|---|---|
| Welcome Bag | 20 £ | 2 286 £ | 4 593 £ |
| Programme de fidélité | 619 £ | 1 708 £ | 3 524 £ |
| Offre la plus rentable | Fidélité | Welcome Bag | Welcome Bag |

La fidélité coûte peu (environ 107 £ par mois de nouveaux clients) mais récompense surtout des clients déjà fidèles : environ 85 % recommandent déjà à partir de la 9e commande. Dans le scénario central, elle ne dépasserait le Welcome Bag que si elle générait au moins 0,66 commande en plus par client au palier.

## Démarche

1. **Préparation des données (SQL, Snowflake) :** chargement du CSV, puis une vue propre sans annulations, retours, prix nuls ni lignes sans identifiant client (397 884 lignes conservées sur 541 909).
2. **Indicateurs (SQL) :** distribution des clients par nombre de commandes, rétention par rang de commande, délai entre commandes, nouveaux clients par mois, panier par rang.
3. **Simulation (Excel) :** feuilles `Données`, `Hypothèses`, `Welcome_Bag`, `Fidélité`, `Synthèse` et `Scénarios`. Toutes les hypothèses sont dans des cellules modifiables.
4. **Restitution (Power BI et note) :** une page sur le comportement client, une page de décision, et une note de synthèse d'une page.

## Hypothèses de la simulation

| Hypothèse | Valeur |
|---|---|
| Marge brute | 40 % du prix de vente |
| Welcome Bag | 2 bons de 5 £, utilisés par 80 % des clients qui reviennent |
| Gain de passage 1re → 2e commande | +2 / +5 / +8 points (prudent / central / optimiste) |
| Gain de passage 2e → 3e commande | +1 / +3 / +5 points |
| Programme de fidélité | 2 produits offerts à chaque palier de 10 commandes, prix médian 1,95 £, coût de 60 % du prix de vente |
| Commandes en plus par client au palier | 0,2 / 0,5 / 1 |

## Test A/B proposé

- **Groupes :** 50 % des nouveaux clients reçoivent le Welcome Bag, les autres rien, tirés au hasard.
- **Durée :** plusieurs mois d'inclusion (environ 155 clients par groupe et par mois), suivi d'au moins 2 mois par client.
- **Indicateurs :** taux de 2e et de 3e commande, marge nette par client.
- **Décision :** déployer si la marge nette par client du groupe A dépasse celle du groupe B (seuil estimé : environ +2 points de passage à la 2e commande).

## Limites

- Les données ne contiennent ni coûts ni marges : la marge, la valeur des bons, leur taux d'utilisation et les gains de passage sont des hypothèses.
- Une partie des clients sont des professionnels (grossistes), non isolés.
- Les achats sans identifiant client sont exclus.
- Décembre 2010 (anciens clients sans historique) et décembre 2011 (mois incomplet) sont écartés de la moyenne des nouveaux clients.
- La rétention est probablement sous-estimée pour les clients récents.
- Le Welcome Bag ne compte que les gains sur les 2e et 3e commandes.

## Structure du projet

```
├── data/
│   ├── raw/                 jeu de données d'origine (non versionné, voir ci-dessous)
│   ├── distribution.csv     clients par nombre de commandes
│   ├── retention.csv        passage à la commande suivante, par rang
│   ├── delai.csv            délai entre commandes, par rang
│   ├── nouveaux_clients.csv nouveaux clients par mois
│   └── panier_par_rang.csv  panier moyen et médian, par rang
├── sql/
│   ├── 01_preparation_indicateurs.sql
│   └── 02_panier.sql
├── simulation/
│   └── simulation_retention.xlsx
├── powerbi/
│   ├── Retail_retention.pbix
│   └── Retail_retention.pdf
└── note/
    └── note_de_synthese.pdf
```

## Reproduire l'analyse

1. Télécharger le jeu de données (voir « Source des données ») et le placer dans `data/raw/online_retail.csv`.
2. Dans Snowflake, exécuter le début de `sql/01_preparation_indicateurs.sql` pour créer la base et la table `VENTES_BRUTES`, puis charger le CSV dans cette table. Exécuter ensuite le reste du script, puis `sql/02_panier.sql`.
3. Exporter les résultats des vues en CSV (dossier `data/`).
4. Ouvrir `simulation/simulation_retention.xlsx` pour consulter ou modifier les hypothèses.
5. Ouvrir `powerbi/Retail_retention.pbix` dans Power BI Desktop.

## Source des données

UCI Machine Learning Repository, jeu de données **Online Retail** : transactions d'un détaillant en ligne britannique, du 1er décembre 2010 au 9 décembre 2011. Le fichier n'est pas inclus dans ce dépôt : [page du jeu de données](https://archive.ics.uci.edu/dataset/352/online+retail). Se référer à cette page pour la licence et la citation.

## Outils

Snowflake (SQL), Excel, Power BI Desktop.

