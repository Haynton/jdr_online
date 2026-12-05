# Une créature = une fiche (refonte des PNJ et des ennemis)

Document de conception, préparé le 5 décembre 2026 avec Anthony. **Pas encore commencé** : la refonte attend la fin du tour par tour (`feature/p3-turn-actions`). Elle aura sa propre branche, partie de `main` une fois le tour par tour fusionné.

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
   - Créature **morte** (état « mort ») : sa fiche est supprimée.
   - Sinon : la fiche reste liée à la table, ses valeurs à jour (points de vie, états, ressources), **jamais remises à zéro**, que le jeton soit sur le plateau ou non.
4. **Les tables existantes** : une fiche par jeton (voir Migration).

## Ce que ça change dans le code (à vérifier en commençant)

- **Fiche copiée sur le jeton** : `BoardToken#copy_character_sheet` et la colonne `board_tokens.sheet` ne servent plus. Les points de vie et les états se lisent toujours sur la fiche (`TokenHitPoints#sheet_holder` renvoie toujours le personnage).
- **Un jeton par carte** (décision d'Anthony, 5 décembre) : une créature peut avoir un jeton sur plusieurs cartes de la même table, **une seule fiche** pour tous (ses points de vie la suivent d'une carte à l'autre), comme un PNJ unique aujourd'hui. La règle de `keep_one_token_of_a_one_of_a_kind_character` (« un jeton par carte ») reste telle quelle.
- **Chiffres des joueurs** : `GameMap#take_token_number` compte aujourd'hui **par fiche** (`token_counters`, clé `character_id`). Avec une fiche par créature, tous seraient « Gobelin 1 » : il faut compter **par nom affiché**.
- **Lettres du MJ** : `BoardToken#letter` lit `placement`, pris sur la carte (`GameMap#take_token_placement`). À revoir pour donner des lettres aux créatures **du même nom**, et seulement quand il y en a plusieurs (décision 2).
- **Nom d'un jeton** : `board_tokens.name` (un nom propre au jeton) fait doublon avec le nom de la fiche. Le nom de la fiche suffit.
- **Bestiaire** : la ligne du bestiaire (« Préparer ma campagne », panneau « Jetons » de la salle de jeu) prend une quantité ; les fiches créées sont nommées comme l'entrée du bestiaire.
- **Créature morte retirée** : sa fiche supprimée avec son jeton. Attention aux lignes qui la citent (tour par tour, journal de la partie, demandes de jet).
- **Inventaire** : `inventory_items` appartient déjà à `Character` ; une fois une fiche par créature, chaque gobelin a naturellement le sien.

## Migration des tables existantes

Une migration de données (une **nouvelle** migration ou une tâche rake, jamais une migration déjà sur `main` modifiée), en une transaction. Pour chaque fiche « copie » qui a des jetons :

1. le **premier** jeton garde la fiche d'origine ;
2. chaque **autre** jeton reçoit une **nouvelle fiche**, copie de l'originale, avec :
   - la fiche copiée sur le jeton (`board_tokens.sheet`, ses points de vie compris) ;
   - ses états (`board_tokens.conditions`) ;
   - son nom propre (`board_tokens.name`), s'il en a un ;
3. toutes ces fiches deviennent « uniques » ;
4. une fiche « copie » **sans jeton** reste telle quelle : elle devient une créature unique pas encore posée.

À vérifier d'abord sur une **copie de la base locale**, avant toute commande sur Heroku (à faire valider, comme toute commande Heroku).

## Ensuite : l'inventaire des créatures

Un ennemi peut utiliser un objet (une potion). Une fois une fiche par créature, son inventaire s'ouvre depuis les carrés dorés des actions de la carte du tour du MJ (`TurnPanelHelper::TURN_DRAWER_BUTTON_CLASSES`, `game_rooms/_game_master_turn_card`), comme « Objets » sur la carte d'un joueur.

## Ensuite : les dégâts selon les défenses

Les dégâts appliqués selon les résistances, immunités et vulnérabilités de la cible (`docs/degats-appliques.md`) viennent **après** cette refonte (décision d'Anthony du 5 décembre) : les défenses d'une créature n'existeront qu'à un endroit, sa fiche.

## Pour finir la refonte

Tests d'intégration et système (bestiaire avec quantité, noms et lettres, créature morte retirée, migration), `docs/salle-de-jeu.md` mis à jour, une entrée à la fin de `docs/historique.md`, captures en clair et en sombre, ordinateur et téléphone.
