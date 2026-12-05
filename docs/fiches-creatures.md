# Une créature = une fiche (refonte des PNJ et des ennemis)

Document de conception, préparé le 5 décembre 2026 avec Anthony. **Fait** dans `feature/p3-creature-sheets` (voir « Avancement » à la fin).

## Pourquoi

Aujourd'hui, le MJ doit comprendre deux sortes de PNJ et d'ennemis :

- une fiche **« copie »** (par défaut) peut être posée plusieurs fois : chaque jeton reçoit une copie de la fiche au moment où il est posé (`BoardToken#copy_character_sheet`, colonne `board_tokens.sheet`), et ses points de vie et ses états vivent sur ce jeton ;
- une fiche **« unique »** (`characters.one_of_a_kind`, aussi les personnages des joueurs et les compagnons) n'a qu'un jeton par carte (`keep_one_token_of_a_one_of_a_kind_character`), et garde ses points de vie et ses états dans sa propre fiche (`TokenHitPoints#sheet_holder`).

La différence est difficile à comprendre, et elle bloque la suite : un inventaire par créature serait partagé par tous les gobelins d'une même fiche « copie ».

## Le principe

**Un jeton sur le plateau = une créature = une fiche.** Toute fiche de PNJ ou d'ennemi devient « unique ». Le réglage « copie / unique » disparaît pour le MJ.

**Une créature fonctionne comme le personnage d'un joueur** (Anthony, 5 décembre : « c'était exactement ça qu'il fallait faire, puisque la table avec les colonnes existe déjà ») :

- une ligne dans `characters`, qui porte tout : sa fiche, ses PV, ses états (`CharacterFighter`), son nom, son inventaire (`inventory_items`) ;
- un jeton qui ne porte que sa place : sa case, `hidden`, son étiquette, son initiative et ce qu'il a fait dans son tour.

Le code des joueurs sert de modèle. Le chemin à part des « copies » est **retiré**, pas réparé : `BoardToken#copy_character_sheet`, les colonnes `sheet`, `conditions` et `name` de `board_tokens`, et `TokenHitPoints#sheet_holder`, un raccourci qui obligeait à dédoubler chaque donnée entre la fiche et le jeton.

## Décisions d'Anthony (5 décembre)

1. **Depuis le bestiaire, une quantité.** Dans la liste du bestiaire (aujourd'hui « + Ajouter » sur chaque ligne), le MJ choisit une quantité : autant de fiches sont créées, une ligne chacune dans l'onglet « Jetons ». Chaque fiche se pose **une seule fois**. Pour en poser une autre, le MJ importe de nouveau, depuis le bestiaire ou depuis ses propres ennemis.
2. **Les noms.**
   - Pour le MJ : des **lettres** (A, B, C, comme les étiquettes du plateau aujourd'hui) quand plusieurs créatures ont le même nom, sauf si le MJ les renomme.
   - Pour les joueurs : des **chiffres** (« Gobelin 1, 2 ») pour les créatures découvertes sur le plateau, sauf si leur nom est différent.
3. **Un jeton retiré du plateau.**
   - Créature **vaincue** (0 PV) : sa fiche est **gardée** (décision du 5 décembre, qui remplace « sa fiche est supprimée » : une créature ressuscitée, ou dont on fouille le butin, en a besoin), rangée à part sous « Vaincus » ; le MJ la supprime quand il veut.
   - Sinon : la fiche reste liée à la table, ses valeurs à jour (points de vie, états, ressources), **jamais remises à zéro**, que le jeton soit sur le plateau ou non.
4. **Les tables existantes** : une fiche par jeton (voir Migration).
5. **D'où vient une créature** (5 décembre) :
   - importée (bestiaire, « Ajouter » d'un PNJ) : une créature, une fiche ;
   - posée depuis le **bestiaire de l'éditeur de cartes** : **chaque jeton posé crée une nouvelle créature** (l'outil du bestiaire reste en main) ;
   - posée depuis l'onglet **« Jetons »** : la créature elle-même, une fois par carte. Posée sur deux cartes, c'est **la même** (un fil rouge les relie : ses points de vie la suivent).

## Ce que ça change dans le code (à vérifier en commençant)

- **Fiche copiée sur le jeton** : `BoardToken#copy_character_sheet` et la colonne `board_tokens.sheet` ne servent plus. Les points de vie et les états se lisent toujours sur la fiche (`TokenHitPoints#sheet_holder` renvoie toujours le personnage).
- **Un jeton par carte** (décision d'Anthony, 5 décembre) : une créature peut avoir un jeton sur plusieurs cartes de la même table, **une seule fiche** pour tous (ses points de vie la suivent d'une carte à l'autre), comme un PNJ unique aujourd'hui. La règle de `keep_one_token_of_a_one_of_a_kind_character` (« un jeton par carte ») reste telle quelle.
- **Chiffres des joueurs** : `GameMap#take_token_number` compte aujourd'hui **par fiche** (`token_counters`, clé `character_id`). Avec une fiche par créature, tous seraient « Gobelin 1 » : il faut compter **par nom affiché**.
- **Lettres du MJ** : `BoardToken#letter` lit `placement`, pris sur la carte (`GameMap#take_token_placement`). À revoir pour donner des lettres aux créatures **du même nom**, et seulement quand il y en a plusieurs (décision 2).
- **Nom d'un jeton** : `board_tokens.name` (un nom propre au jeton) fait doublon avec le nom de la fiche. Le nom de la fiche suffit.
- **Bestiaire** : la ligne du bestiaire (« Préparer ma campagne », panneau « Jetons » de la salle de jeu) prend une quantité ; les fiches créées sont nommées comme l'entrée du bestiaire.
- **Créature vaincue** : sa fiche gardée, rangée sous « Vaincus » (voir Avancement, étape 5). Sa suppression, demandée par le MJ, passe par celle d'un PNJ (attention aux lignes qui la citent : tour par tour, journal de la partie, demandes de jet).
- **Inventaire** : `inventory_items` appartient déjà à `Character` ; une fois une fiche par créature, chaque gobelin a naturellement le sien.

## Migration des tables existantes

Une migration de données (décision : une **migration**, `GiveEachCreatureItsOwnSheet`), en une transaction. **« La même partout »** (décision du 5 décembre) : sur chaque carte, le n-ième jeton d'une fiche « copie » devient la n-ième créature, la même d'une carte à l'autre ; elle prend ce que garde son jeton touché en dernier. Les jetons dessinés des cartes (`layout["tokens"]`) suivent, dans leur ordre. Les compteurs des chiffres des joueurs (`token_counters`) passent d'une clé par fiche à une clé par nom (le plus grand gardé). Pour chaque fiche « copie » qui a des jetons :

1. le **premier** jeton garde la fiche d'origine ;
2. chaque **autre** jeton reçoit une **nouvelle fiche**, copie de l'originale, avec :
   - la fiche copiée sur le jeton (`board_tokens.sheet`, ses points de vie compris) ;
   - ses états (`board_tokens.conditions`) ;
   - son nom propre (`board_tokens.name`), s'il en a un ;
3. toutes ces fiches deviennent « uniques » ;
4. une fiche « copie » **sans jeton** reste telle quelle : elle devient une créature unique pas encore posée.

Vérifiée sur une **copie de la base locale** (`jdr_online_migration_check`) le 5 décembre, avant toute commande sur Heroku (à faire valider, comme toute commande Heroku).

## Ensuite : l'inventaire des créatures

Un ennemi peut utiliser un objet (une potion). Une fois une fiche par créature, son inventaire s'ouvre depuis les carrés dorés des actions de la carte du tour du MJ (`TurnPanelHelper::TURN_DRAWER_BUTTON_CLASSES`, `game_rooms/_game_master_turn_card`), comme « Objets » sur la carte d'un joueur.

## Ensuite : les dégâts selon les défenses

Les dégâts appliqués selon les résistances, immunités et vulnérabilités de la cible (`docs/degats-appliques.md`) viennent **après** cette refonte (décision d'Anthony du 5 décembre) : les défenses d'une créature n'existeront qu'à un endroit, sa fiche.

## Pour finir la refonte

Tests d'intégration et système (bestiaire avec quantité, noms et lettres, créatures vaincues, migration), `docs/salle-de-jeu.md` mis à jour, une entrée à la fin de `docs/historique.md`, captures en clair et en sombre, ordinateur et téléphone.

## Avancement (`feature/p3-creature-sheets`)

1. Fait : la migration (une fiche par jeton, « la même partout », compteurs par nom).
2. Fait : toute fiche unique dans le code. Plus de réglage « copie / unique », plus de couronne, plus de fiche copiée sur le jeton (`copy_character_sheet`, `sheet_holder` retirés) ; un jeton par carte pour toute créature (`keep_one_token_of_a_character`, erreur `character_twice` d'une carte dessinée) ; chiffres des joueurs comptés par nom (`GameMap#take_token_number`) ; bestiaire de l'éditeur : un jeton posé, une créature.
3. Fait : la quantité du bestiaire (« − 1 + » avant « Ajouter », de 1 à 20, `Catalogs::CreatureCopier::QUANTITY_MAX`), les fiches nommées comme l'entrée ; et le renommage, dans la fenêtre de la créature seulement (le serveur refuse un nom de jeton ; ses jetons reprennent un numéro de leur nouveau nom, et la barre des combattants suit en direct).
4. Fait : les lettres du MJ par nom (`token_counters[nom]["placed"]`), montrées seulement une fois que deux créatures du même nom ont été posées sur la carte, puis gardées ; PNJ, ennemis et compagnons de même. La migration les redonne par nom aux tables existantes.
5. Fait : **une créature à 0 PV est vaincue** (`Character#defeated?`, `CharacterFighter` ; jamais un personnage de joueur, qui est mourant), décision d'Anthony du 5 décembre : sa fiche est **gardée** et rangée dans un groupe plié « Vaincus (n) » au pied de la liste, dans le panneau « Jetons » et dans « Préparer ma campagne » (`defeated_npcs`, `game_tables/npcs/_defeated_group`). Son jeton reste sur le plateau. Le MJ en supprime une par sa fenêtre, ou toutes par « Supprimer les vaincus » (`GameTables::DefeatedNpcsController`, après la question de la fenêtre de confirmation). Rendue des PV (fiche rapide, annulation d'une attaque depuis le fil), elle revient seule dans « PNJ et ennemis » ; le panneau « Jetons » du MJ suit en direct, d'où que viennent les PV (`NpcListSender`, appelé par la fiche quand elle tombe à 0 ou en revient). Plus tard : le butin (l'inventaire d'une créature, à fouiller une fois vaincue) et la résurrection.
6. Fait : les colonnes `board_tokens.sheet`, `conditions` et `name`, `game_maps.tokens_placed` et `characters.one_of_a_kind` retirées (`RemoveCreatureCopyColumns`, réversible : elles reviendraient vides). Le jeton ne garde plus d'états à lui (`TokenHitPoints` n'inclut plus `FighterConditions` : tout passe par `conditions_holder`, le personnage). Le test de la migration d'avant remet les colonnes le temps de chaque test, dans sa transaction.
