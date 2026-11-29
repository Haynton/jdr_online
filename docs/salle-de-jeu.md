# La salle de jeu : comportements attendus

Ce document décrit la salle de jeu telle qu'elle a été validée par Anthony le 26 novembre 2026, sur la branche `feature/p1-game-room-frame`. Il sert de cahier des charges pour la brancher sur le vrai plateau (branche de Julien), les dés du serveur et le temps réel : **la forme et les comportements décrits ici sont validés**, seuls les points marqués « simulé » ou « à brancher » restent à faire.

Les fichiers cités sont ceux de la première version. **La maquette, ce sont des captures de la vraie salle** (voir « Captures » à la fin), fidèles au pixel : elles s'importent dans Figma comme des images.

## Ce qui est en ligne, ce qui ne l'est pas encore

Les parties **simulées** (rien d'enregistré ni de partagé) ne s'affichent qu'**en développement et dans les tests** (`GameRoom.preview_features?`, décision du 26 novembre : un joueur en ligne ne rencontre jamais une fonction qui oublie ce qu'elle a fait) :

- le **tour par tour** (« Lancer le tour par tour », la question sur l'initiative, la préparation, les tours, la réorganisation) ;
- les **états** (fiche rapide du MJ, « Ma fiche ») et les PV des **PNJ et ennemis** (un jeton n'a pas encore ses propres PV). **Les PV, les PV temporaires, l'Inspiration, les emplacements de sorts, les ressources de classe et les dés de vie d'un joueur sont enregistrés** depuis le 26 novembre (voir « Fiche rapide »), en ligne aussi ;
- plus rien du plateau : la carte du plateau (depuis `feature/p1-board-map`) et ses jetons (depuis `feature/p1-board-tokens`) sont enregistrés et partagés, en ligne.

En ligne, tout le reste marche pour de vrai : le cadre, les panneaux, les fenêtres de la bibliothèque, « Donner » un objet, la fiche complète, les paramètres de la partie, les réglages de chacun ; le chat (messages en direct et fil de jeu, depuis `feature/p1-game-room-chat`) ; les dés, l'avantage, le jet caché du MJ et le jet d'initiative (depuis `feature/p1-game-room-dice`) ; les caméras et les outils de carte sont annoncés « Bientôt ». Brancher une partie simulée (voir les tableaux « à brancher ») la fait sortir de `preview_features?`.

## Principes

- **Un plateau sur tout l'écran, des îlots qui flottent dessus.** La navigation de l'application disparaît dans la salle. Rien ne pousse le plateau : panneaux, fiches et fenêtres se posent par-dessus.
- **Une mesure pour tous les îlots** : 60 px de haut (îlots du haut, chat replié, barre des combattants, bouton « Visio »), 60 px de large pour la barre d'outils repliée, **12 px entre deux îlots**, 16 px des bords de l'écran. Fond `surface`, bordure `line`, ombre, coins arrondis de 12 px (`GameRoomHelper::ISLAND_CLASSES`).
- **Le modèle de jeu décide, l'interface garde sa forme.** Ce qui relève des règles (jet d'initiative, case de CA, ligne sous le nom, états, emplacements de sorts, jauge de PV) est déclaré par le modèle de la table (JSON), jamais écrit pour D&D dans le code. Un modèle qui n'a pas un élément ne l'affiche pas.
- **Les permissions se vérifient côté serveur.** Masquer un bouton à un joueur ne suffit jamais.
- **Ce que chacun règle pour lui** (taille des caméras, chat caché, barre dépliée au survol...) est gardé dans son navigateur (`localStorage`). Tout le reste (état de la partie) sera enregistré et partagé.

## Disposition de l'écran (à partir de 768 px)

| Emplacement | Élément | Fichier |
|---|---|---|
| Haut gauche | Îlot du nom : d20 (pas un lien), nom de la table (`h1`, 288 px au plus), rôle (« MJ », « Joueur ») | `game_rooms/_top_bar` |
| Haut, centré sur l'écran | Ligne des caméras (320 px gardés de chaque côté pour les îlots) | `game_rooms/_video` |
| Haut droite | Îlot : Paramètres, Quitter la partie (demandé d'abord), avatar (info-bulles sous les boutons) | `game_rooms/_top_bar` |
| Gauche, centrée en hauteur | Barre d'outils | `game_rooms/_toolbar` |
| À droite de la barre, centré sur la hauteur de l'écran comme elle | Panneau ouvert (360 px de large, aussi haut que son contenu : un panneau court au niveau de la barre, un long jusqu'à 88 px du haut et du bas, 12 px sous les îlots, puis il défile) | `game_rooms/_panel` |
| Bas, à gauche du chat | Barre des combattants ; ses fiches rapides s'ouvrent au-dessus | `game_rooms/_combat_strip` |
| Bas droite | Chat (à partir de 1024 px) | `game_rooms/_chat` |
| Tout l'écran, sous les îlots | Le plateau (la carte posée) | `game_tables/show` |

Sur téléphone (simplifié, décision) : la barre d'outils en bas, un panneau prend l'écran au-dessus ; ni barre des combattants, ni chat, ni caméras, ni avatar. **À trancher** : où voir les joueurs sous 768 px.

## Barre d'outils (gauche)

- Outils en **groupes sous un petit nom**, séparés d'un trait :
  - MJ : **Carte** (Cartes, Outils de carte · bientôt), **Biblio.** (PNJ et ennemis, Objets), **Dés** (Dés, avec le jet d'initiative dans le même panneau).
  - Joueur : **Fiche** (Ma fiche), **Biblio.** (Règles : seulement les fiches que le modèle montre aux joueurs, `"players": true` : jouer, actions, combat, dégâts et soins, exploration, glossaire ; décision du 28 novembre), **Dés**.
- Repliée : icônes seules, centrées, 60 px de large. **Elle se déplie au survol** (après 150 ms) ou quand le clavier y entre avec un focus visible : seule sa largeur glisse (60 → 240 px, 200 ms), les noms apparaissent en fondu. Le nom d'un groupe passe de centré à aligné à gauche, en fondu.
- **Elle se replie dès qu'on choisit un outil**, jusqu'à ce que la souris la quitte (les noms couvraient le panneau ouvert). Fermer un panneau à la souris ne la redéplie pas.
- Le dépliage au survol se coupe dans Paramètres › Affichage (« Déplier la barre au survol », le clavier la déplie toujours).
- Un outil à venir porte un petit point et « (bientôt) ».
- Chaque outil ouvre son panneau, un seul à la fois ; le même outil, la croix ou Échap le ferment, et le focus revient à l'outil. Le panneau ouvert est retenu pour l'onglet (`sessionStorage`) : un rafraîchissement le rouvre.

## Panneaux (MJ)

### Cartes
- Une carte par carte de la table : aperçu (dessin, jetons, zones bloquantes), nom, taille de grille.
- **« Placer »** (carte dessinée) : affiche la carte sur le plateau ; le bouton devient **« Retirer »** (doré, enfoncé), qui la retire. Une seule carte sur le plateau à la fois. **Enregistré** (`game_tables.board_game_map_id`) et vu de toute la table en direct. Serveur : MJ de la table, une de ses cartes dessinées, sinon 404 (`GameTables::BoardMapsController`). Une carte envoyée en image seule, avant l'éditeur, n'a pas de bouton : elle n'a pas de grille.
- Crayon : ouvre la carte dans l'éditeur (page entière).
- **« Ajouter une carte »** : ouvre **dans la salle** la fenêtre « Importer depuis Mes cartes » ; la carte choisie est copiée dans la table, la salle se rafraîchit, le panneau reste ouvert.

### PNJ et ennemis
- « Ajouter depuis le bestiaire » et « Créer un PNJ ou un ennemi » ouvrent leurs fenêtres **dans la salle** (jamais l'étape de création de la table).
- Une ligne par PNJ ou ennemi de la table : nom, « Ennemi · FP 1/4 · CA 15 · PV 10 », la ligne ouvre sa fenêtre.
- **« Placer »** : prend la créature **comme outil, comme un jeton dans l'éditeur de cartes** (voir Plateau). Sans carte sur le plateau, le bouton est grisé, ne fait rien et le dit (« Placez d'abord une carte sur le plateau »).

### Objets
- Recherche sans accents, objets par catégorie ; un objet ouvre ses détails (valeurs, description).
- « Créer un objet » ouvre sa fenêtre dans la salle.
- **« Donner »** : fenêtre « Donner « Arc court » » → à qui (personnages terminés des joueurs), combien (1 à 99) → « Donner ». **Enregistré** : une copie de l'objet entre dans l'inventaire du personnage ; bulle « 3 × « Dague » donnés à Aria. ». Serveur : MJ de la table, objet du catalogue de la table, personnage d'un de ses joueurs, sinon 404 (`GameTables::ItemGiftsController`).
- **« Donner de l'argent »** (sous « Créer un objet ») : fenêtre → à qui, quelle pièce (celles du modèle, l'or d'office), combien → « Donner ». **Enregistré**, jamais au-delà du maximum de la pièce ; bulle « 10 po donnés à Brunhild. » et ligne du chat « Le MJ a donné 10 po à Brunhild. » (`GameTables::MoneyGiftsController`, MJ seulement, 404 sinon).
- Chaque objet de la liste : son nom sur une ligne, ses dégâts ou sa CA dessous, son (i) après le nom.

### Les panneaux de la fiche (joueur)
**Toute la fiche est dans les panneaux** (décision du 26 novembre) : le groupe « Fiche » de la barre a « Ma fiche », « Compétences », « Inventaire », « Sorts », « Capacités » et « Détails ». La fiche complète ne s'ouvre plus que pour **modifier** ce qui peut l'être. Un outil vide n'apparaît pas (`GameRoom#tool_groups`) : « Sorts » pour un personnage sans sorts, « Compétences » pour un modèle sans compétences.

#### Ma fiche
Ouvert par l'outil « Ma fiche » **ou par son propre portrait** dans la barre des combattants (le joueur n'a plus de fiche rapide au-dessus de la barre ; un second clic sur le portrait ferme le panneau, le focus revient à ce qui l'a ouvert). Dans l'ordre où on le lit en combat :
- **Un niveau donné par le MJ** (voir « Montée de niveau ») : en tête, un encadré doré « Le MJ vous donne le niveau 4. » et « Passer au niveau 4 », qui ouvre la fenêtre de ses choix.
- Une **petite photo** (48 px), le nom, les choix (classe, sous-classe, historique, espèce).
- La **CA** dans sa case dorée, **calculée** d'après ce qu'il porte (armure équipée + DEX dans son plafond, ou défense sans armure, + bouclier, + le bonus du MJ ; règle `worn_armor_class`), puis les valeurs qu'un joueur regarde en combat, dans des cases de même taille qui passent à la ligne : **initiative, vitesse, dés de vie, bonus de maîtrise** (`PlayerSheetPanelsHelper::QUICK_STAT_FIELD_KEYS`). Leur nom court est l'abréviation du modèle (« Vit. (m) », « Maîtrise »), sinon leur libellé, sur deux lignes au plus. L'initiative tirée (simulée) reste dans la barre des combattants.
- **Combat**, la même carte que la fiche rapide du MJ (`game_rooms/_fighter_status`, `fighter_card_controller.js`) : PV avec − et + (l'anneau du portrait suit), à 0 PV les **jets contre la mort**, « Ajouter un état », puis **les attaques des armes équipées** (`CharacterSheets::WeaponAttacks` : bonus pour toucher, dégâts ; une arme polyvalente a une seconde ligne « à deux mains » sans bouclier), mises à jour à l'instant quand l'équipement change.
- **Caractéristiques** : six cases (abréviation, modificateur en grand, score avec le bonus de l'historique). Un **jet de sauvegarde maîtrisé** s'affiche dans la case de sa caractéristique, à côté du score : un point doré et son bonus (« 14 ● +4 »), avec une légende dessous (« ● Jets de sauvegarde »).
- **« Changer mes maîtrises »** (quand sa classe donne un style de combat ou des maîtrises d'armes ; les règles disent après un repos long, le MJ juge) : la liste de l'étape Compétences dans la fenêtre de la salle, dans ce que donnent sa classe et son niveau ; le changement s'écrit dans le chat (« Brunhild change ses maîtrises : + Défense, Arcs longs · − Archerie. »). La propriété d'une sorte d'arme maîtrisée s'affiche sur sa ligne d'attaque.
- **« Modifier ma fiche »** (bouton secondaire, crayon) : le formulaire du nom, de l'identité, de la description et de la photo, **dans une fenêtre de la salle**. « Annuler » la ferme ; « Enregistrer » rafraîchit la salle, qui montre le changement, fenêtre fermée. Le joueur ne quitte jamais la partie.

#### Compétences
**Toutes** les lignes de bonus, par section du modèle (« Jets de sauvegarde », « Compétences »), comme au récapitulatif : un point plein si maîtrisé, le nom, la caractéristique, le bonus à droite. Toutes, pas seulement les maîtrisées : le MJ peut demander n'importe quel jet.

#### Inventaire
Dans l'ordre (retours d'Anthony du 26 novembre) :
- **Argent** : les pièces du modèle (cinq en fantasy : pc, pa, pe, po, pp) en petites cases, toujours affichées, 0 compris ; dessous, **un seul formulaire** : la pièce, la somme entre « − » et « + » (le compteur de la fiche, jamais les flèches du navigateur), **« Ajouter »** et **« Retirer »** (partage du butin, achat, vente ; décision : le joueur aussi ajoute). Jamais sous 0 (« Il n'y a que 18 po dans la bourse. » sous le formulaire) ni au-delà du maximum. Enregistré (`GameTables::PursesController` : un joueur accepté, son personnage terminé, une pièce du modèle ; 404 sinon, MJ compris).
- **Équipement** : armes, armures et boucliers. Le nom sur une ligne (« 8 × Javeline »), dégâts ou CA dessous ; un **interrupteur « Équipé »** par ligne, le mot « Équipé » écrit une fois en tête de la colonne (chaque interrupteur s'appelle « Équiper « Lance » » pour les lecteurs d'écran). **Une armure et un bouclier à la fois** : en équiper une retire l'autre. À la fin de la création, la première armure, le premier bouclier et toutes les armes de départ sont équipés. Équiper ou retirer **met à jour aussitôt la CA et les attaques**, chez le joueur et dans la fiche rapide du MJ (`GameTables::InventoryItemsController#update`).
- **Dans le sac** : le reste, même disposition, le (i) après le nom quand l'objet a une description.
- Le bouton **« −1 »** d'une ligne (à bordure : un simple − se lisait comme une valeur vide) **retire un exemplaire** (une flèche tirée, une potion bue ; décision : un à la fois), sans question ; le dernier exemplaire est demandé d'abord (« Retirer « Dague » de l'inventaire ? », en rouge) et retire la ligne (`GameTables::InventoryItemsController#destroy`, `InventoryItem#take_one_away`). Le serveur redessine la liste en place (`#game-room-inventory`), le panneau reste ouvert. Tri par nom, sans tenir compte des accents.
- « Rien dans l'inventaire. » quand il n'y a ni objet ni valeur.

#### Sorts
En tête, ce qu'on regarde en lançant un sort : le **DD et l'attaque des sorts** (« DD sorts », « Att. sorts »), puis les **emplacements de sorts**, cochés quand ils sont utilisés. Puis les sorts par groupe, comme au récapitulatif (toujours préparés, sorts mineurs, sorts préparés de niveau 1…), chacun avec son école. La fiche rapide du MJ garde aussi les emplacements.

**« Changer mes sorts »**, en tête du panneau (décision du 26 novembre : **quand il veut**, dans les nombres de sa classe et de son niveau, vérifiés par le serveur, `CharacterSpellsValidator`), ouvre **la liste de l'étape Sorts de la création** dans la grande fenêtre de la salle, resserrée (`compact:`, demande d'Anthony : sans les emplacements, déjà dans le panneau derrière ; la recherche, son nom dans le champ, et les filtres sur une ligne ; 24 px entre les blocs) : recherche, filtres, sorts toujours préparés, compteurs « 2 sur 3 choisis », détails de chaque sort. « Enregistrer » rafraîchit la salle et **écrit le changement dans le chat**, pour que le MJ le voie : « Mirelle change ses sorts : + Aide · − Soins. » (les noms en notation neutre, la phrase dans la langue de chaque lecteur, événement `spells_changed`). Trop de sorts dans un groupe : la liste revient avec son erreur. `GameTables::SpellChoicesController` (un joueur accepté, son personnage terminé, une classe qui a des sorts à choisir ; 404 sinon, MJ compris).

#### Capacités
Les capacités, traits et dons du personnage (`CharacterSheets::Features`), **par l'option qui les donne** (« Classe · Rôdeur », « Historique · Criminel », « Espèce · Elfe »), jusqu'à son niveau, une fois chacune. Chaque ligne ouvre **son résumé** (deux ou trois phrases, catalogue `feature` de la table) dans la fenêtre des détails. Absent quand les options ne nomment aucune capacité (« Horreur cosmique »). Le MJ les lit sur la fiche complète.

#### Montée de niveau
**Le MJ donne le niveau** (décision du 26 novembre) : « Donner le niveau 4 » dans la fiche rapide d'un joueur, après une question ; le chat l'écrit (« Le MJ donne le niveau 4 à Brunhild. ») et la salle de toute la table se rafraîchit. Un niveau à la fois, jusqu'au 20 ; la fiche rapide dit ensuite « Niveau 4 en attente des choix du joueur ». **Le joueur fait ses choix dans une fenêtre de la salle** (« Passer au niveau 4 » en tête de « Ma fiche ») : les capacités gagnées à ce niveau, puis seulement ce que le niveau demande, chaque choix avec son erreur dessous :

**Multiclassage** (décision du 28 novembre, règle optionnelle que le MJ allume dans les Réglages) : en tête de la fenêtre du niveau, la classe dans laquelle le prendre : ses classes avec leur niveau, puis les autres dont il remplit les prérequis (13 dans leurs caractéristiques principales et dans celles des siennes), les autres grisées avec ce qu'elles demandent. Le dé de vie, les capacités, les améliorations et l'expertise de la fenêtre sont ceux de la classe choisie, à son niveau dans cette classe ; la fiche écrit « Guerrier 2 · Magicien 1 ». La sous-classe d'une seconde classe se choisit dans la même fenêtre, quand son niveau dans cette classe l'atteint. Chaque classe qui lance des sorts a ses propres sorts, à son niveau : « Changer mes sorts » a un onglet par classe, le panneau « Sorts » donne le DD et l'attaque de chacune, et les emplacements suivent la table du lanceur multiclassé (la magie de pacte de l'occultiste à part, rendue après un repos court). Avec deux Défenses sans armure, « Ma fiche » propose de choisir celle qui compte.
- **Points de vie** : la moyenne (« Moyenne : +8 PV ») ou un lancer du dé de vie, selon la règle de la table, les deux au choix quand elle le laisse au joueur ; le serveur lance.
- **Sous-classe**, au niveau où elle arrive, parmi celles de sa classe.
- **Amélioration de caractéristique**, aux niveaux de sa classe : 2 points à répartir (+2 à une, ou +1 à deux), jamais au-delà du maximum.
- **Expertise**, quand sa classe en donne une à ce niveau, parmi ses compétences maîtrisées.
« Passer au niveau 4 » écrit le niveau, recalcule le maximum de PV et augmente les PV actuels d'autant, et l'écrit dans le chat (« Brunhild passe au niveau 4 : dé de vie 7, +9 PV. »). « Plus tard » ferme la fenêtre, le niveau reste en attente. Les nouveaux sorts et maîtrises d'armes se choisissent ensuite dans « Changer mes sorts » et « Changer mes maîtrises ».

#### Détails
**Tout le reste de la fiche**, calculé et non écrit à la main (`PlayerSheetPanelsHelper#own_detail_sections`) : ce que montre la fiche complète, moins ce qu'un autre panneau montre déjà. Rangé par section du modèle, avec les cases du récapitulatif : en fantasy, taille, alignement, langues et niveau, puis l'apparence physique (âge, taille, poids, yeux, cheveux, peau). **Les longs textes** (apparence, traits, histoire, capacités) **n'y sont pas** (décision du 26 novembre : trop longs pour un panneau étroit, peu utiles en partie) : ils se lisent et se changent dans « Modifier ma fiche ». Vérifié sur les douze personnages du seed : à part ces textes, rien de la fiche ne manque aux panneaux.

Dans Inventaire et Sorts, chaque objet et chaque sort ouvre **ses détails dans une fenêtre** (la même que sur la fiche, une seule pour la salle) ; Échap la ferme et laisse le panneau ouvert. Tout est en lecture seule, sauf les PV, les états et les emplacements (simulés) et le retrait d'un objet (enregistré).

### Dés (MJ et joueur)

Fait dans `feature/p1-game-room-dice` (captures `17` et `18`). **Le serveur lance**, jamais le navigateur (`DiceRolls::Roller`), et chaque jet est écrit dans le fil de la table, en direct (voir « Chat »).

- **Le panneau** (`game_rooms/panels/_dice`, `GameRoomDiceHelper`), un vrai formulaire, qui marche sans JavaScript : les sept dés en pastilles (d4, d6, d8, d10, d12, d20, d100 ; le d20 choisi d'avance, le choisi en doré tonal ; sans titre « Dé » au-dessus, décision : les dés parlent d'eux-mêmes, le nom reste pour les lecteurs d'écran), le **nombre de dés** (1 à 20) et le **bonus** (−50 à +50) entre − et +, le **mode**, puis « Lancer ». Le **dernier jet** de celui qui lit s'affiche **juste sous « Lancer »**, son total en grand, sa notation et ses dés (« 19 · 1d20+5 (Avantage) · 14, 1 », lu par les lecteurs d'écran) : il reste en vue sans défiler.
- **Les modes viennent du modèle** (`character_fields.dice_rolls.modes`, vérifiés par `SheetTemplates::DiceRollsCheck`) : « Fantasy héroïque » déclare **Avantage** et **Désavantage** (deux dés, le meilleur ou le pire), **sur n'importe quel dé** (décision du 26 novembre : avant, le d20 seul), chacun avec son aide en info-bulle. Choix « Normal | Avantage | Désavantage » au dessin du sélecteur de thème, libellés de 13 px (décision), **grisé** dès qu'on choisit plusieurs dés (`dice_panel_controller.js` ; le serveur refuse ce jet de toute façon). Un modèle sans modes (« Horreur cosmique ») n'a pas ce choix. Le nom du mode est écrit par le modèle, dans sa langue (« 1d6 (Avantage) »).
- **Jet caché** (MJ seulement, interrupteur) : la ligne du fil est réservée au MJ (`chat_messages.game_master_only`), envoyée sur son seul flux (`GameTableChannel::GAME_MASTER_AUDIENCE`, que sa salle écoute en plus de celui de la table), jamais lue dans le fil d'un joueur ; elle commence par un œil barré et « Vu par vous seul » (comme toute ligne réservée au MJ : un emplacement de sort dépensé). Demandé par un joueur, « caché » est ignoré : le jet va à toute la table.
- **Jet d'initiative**, sous le résultat, d'après la règle du modèle (`dice_rolls.initiative` : son nom, son dé, le champ ajouté pour un personnage, `modifier_from`, et pour un PNJ, `npc_modifier_from` ; fantasy : un d20 plus l'Initiative, ou la Dextérité d'un PNJ). Un **joueur** lance pour son personnage terminé ; le **MJ** choisit un PNJ ou un ennemi de la table dans une liste (décision : **il ne lance pas pour les joueurs**, chacun lance la sienne ; refusé aussi par le serveur). Le mode et le jet caché s'y appliquent, pas le dé, le nombre ni le bonus. La valeur ajoutée est calculée comme sur la fiche (`Character#computed_sheet_values`). Dans le fil : « Elowen · Initiative : 1d20+2 : 8 → 10 ».
- **Serveur** : `POST /game_tables/:id/dice_roll` (`GameTables::DiceRollsController`), seulement pour quelqu'un d'accepté à la table (404 sinon) ; `DiceRolls::Recorder` (les dés du panneau) ou `DiceRolls::InitiativeRecorder` (son bouton envoie le même formulaire avec `dice_roll[initiative]`). Un jet que le panneau ne propose pas répond 422.
- **La barre des combattants suit ces jets** : son ordre d'initiative prend le dernier jet de chaque combattant (`ChatMessage.initiative_rolls_of`, l'événement garde l'`id` du personnage), sinon le d20 simulé ; **chaque ennemi a son propre jet**, même de la même sorte (décision : « Guerrier gobelin 2 » ne lance pas pour les trois) ; après chaque jet, d'un joueur ou du MJ, le serveur envoie les nouveaux rangs **au MJ seul** (`CombatStrip.broadcast_initiative_ranks`, `game_rooms/_combat_initiative_ranks`), sa barre les prend sans recharger (le rang de chaque place, « Loup, initiative 13 » pour les lecteurs d'écran) et « Prêt » range d'après eux ; un ordre déjà commencé n'est pas chamboulé.
- **Le dé du lancer** (`feature/p1-dice-roll-animation`, décisions du 28 novembre) : **seulement chez celui qui lance** (la réponse Turbo Stream de son jet, jamais diffusée à la table), une **carte au centre de l'écran** (le dessin des îlots) avec les dés et le résultat : chaque dé (SVG aux coins arrondis, éclairé d'en haut à gauche, ses faces du bas plus foncées, `DieShapesHelper`, `shared/_die`, le d100 dessiné en d10) **tombe du haut de la carte, s'écrase un peu, rebondit deux fois en tournant et en basculant en profondeur**, chaque dé à sa façon (délai, sens, rebond), son chiffre gravé qui change en fondu, le bruit d'un vrai dé quand chaque dé touche la table (enregistré par Anthony, `app/assets/sounds/die_thrown_on_table.m4a`, joué par `dice_sound.js`, activé par défaut). Dans **Paramètres › Affichage**, chacun peut éteindre « Animation des dés » (plus de carte ni de son, le résultat reste dans le panneau et le chat) ou seulement « Son des dés » (grisé quand l'animation est éteinte), ses chiffres défilent de moins en moins vite (pour le spectacle, tirés par la page), puis il **s'arrête sur la face tirée par le serveur** ; le total vient dessous (« 14 + 5 = 19 », le nombre seul pour un dé sans bonus), et la carte s'efface au bout de 2 s. En avantage, le dé écarté s'estompe ; au-delà de 6 dés, seuls les 6 premiers sont dessinés. Un **20 ou un 1 naturel** sur un d20 seul colore le dé (doré ou rouge) et le bord de la carte, avec « Réussite critique » ou « Échec critique » ; **sans lueur ni éclat** (décision). Pas de mouvement si l'appareil en demande moins. Caché aux lecteurs d'écran (le panneau et le chat disent le résultat). Le jet garde pour lui le dé, les dés gardés et le bonus (`DiceRolls::Animation`). Fichiers : `shared/_dice_roll_card` (aussi sur les pages d'erreur), `DiceRollCardsHelper`, `dice_roll_animation_controller.js`, animations `dice-drop` et `dice-spin` (`application.css`), zone `#dice-roll-stage` (`layouts/game_room`). Essayé en CSS et SVG ; three.js reste une piste si on veut un vrai dé en 3D.
- **Pas encore** : le tour par tour lui-même reste simulé dans la page du MJ (voir « Ce qui reste simulé ») ; le MJ ne demande pas encore un jet à un joueur ou à toute la table ; quand on lance soi-même, le chat ne descend pas jusqu'au jet (un événement n'est jamais une ligne « à soi », il montre « Nouveaux messages »).

## Plateau

- **La carte posée prend tout l'écran**, sous les îlots, aussi grande qu'elle tient sans être coupée ; le reste de l'écran prend la couleur du fond de la carte. Sans carte : un écran d'attente au centre, qui dit au MJ de placer une carte depuis le panneau Cartes, et aux joueurs que le MJ n'en a pas encore posé.
- **Chacun voit la carte posée**, joueurs compris, et la voit changer en direct quand le MJ en pose une autre ou la retire (`BoardMapChanger`, par `GameTableChannel`). **Deux versions, préparées par le serveur** (`BoardHelper`) : les joueurs ne reçoivent ni les jetons de l'éditeur (ils diraient où attendent des ennemis cachés), ni les zones bloquantes ; le MJ voit en plus, en rouge, **ce que les joueurs ne peuvent pas atteindre** : les zones peintes, le vide et les murs qui arrêtent un pion (`map_editor/passage.js`). Chaque page n'a que le plateau de son public (`#game-room-board-player`, `#game-room-board-game-master`) : les joueurs reçoivent le leur par le flux de la table, le MJ le sien par la réponse à son clic.
- **Zoom et déplacement de la carte, pour chacun seulement** (ni enregistrés ni partagés, `board_zoom_controller.js` sur `map_editor/board_view.js`, gestes partagés avec l'éditeur dans `map_editor/gestures.js`) : la molette zoome autour du pointeur, deux doigts sur un pavé tactile déplacent et le pincement zoome (Safari compris), deux doigts sur un téléphone. **Le clic gauche ne fait que sélectionner** (décision de Julien : un jeton, et plus tard le saisir pour le déplacer) : la carte se déplace avec **Espace + glisser** (pointeur sur la carte, jamais pendant une saisie), **le clic de la molette + glisser**, deux doigts, ou **la main** (bouton enfoncé, ou touche H), comme dans l'éditeur ; le curseur reste la flèche, une main seulement en déplacement. En bas à gauche, les boutons de l'éditeur de cartes (`MAP_FLOATING_BUTTON_CLASSES`), en ligne : « Déplacer la carte » (la main, dorée quand elle est enfoncée ; son info-bulle rappelle tous les gestes), « Zoomer », « Dézoomer », « Afficher toute la carte » (à partir de 768 px ; sur téléphone, deux doigts). La barre des combattants s'arrête avant eux : ses portraits défilent plutôt que de passer dessous. La carte peut dépasser de ses bords de la place des îlots, pour qu'une case cachée dessous revienne au centre. Une autre carte posée repart de la carte entière. Pour montrer un endroit à toute la table : un **ping**, à venir.
- **Le plateau en trois couches** (décision de Julien, 26 novembre) : le fond (la carte, dessinée une fois ; changée seulement quand le MJ pose une autre carte), la grille et ce qui bloque, les jetons (seule couche que touchent les coups de la partie).
- **Placer une créature** :
  1. « Placer » sur la créature (panneau PNJ et ennemis) → elle devient l'outil, son bouton passe en doré enfoncé ; une bulle en haut : « Cliquez sur une case pour placer « Gobelin ». Maj + clic pour en placer plusieurs. Échap pour arrêter. » ; curseur en croix sur la carte.
  2. Un clic pose son jeton **dans la case visée**, **enregistré** (`GameTables::BoardTokensController`, MJ seulement, 404 sinon), **puis lâche la créature** (décision de Julien : un jeton à la fois par défaut). **Maj + clic** pose le jeton et garde la créature en main, pour une bande.
  3. **Un jeton par case** (décision revue après essai : un clic de trop empilait les gobelins), **jamais sur une case bloquée ni sur le vide**, comme dans l'éditeur (`MapPassage#blocked_cells`) : refusé par la page (données `blocked-cells` du MJ) et par le serveur (`BoardToken`, `cell_taken`, `cell_blocked`), la créature reste en main. La case bloquée n'est vérifiée qu'à la pose : le MJ passera partout en déplaçant un jeton. Un jeton de l'éditeur sur le vide n'est pas recopié.
  4. Échap (où que soit le focus), le clic droit, un second clic sur « Placer » ou le retrait de la carte la lâchent.
- **Placer un personnage de joueur** (MJ seulement, décision de Julien : le joueur ne se pose pas lui-même) : **« Placer sur la carte » dans sa fiche rapide** (clic sur son portrait dans la barre des combattants), même déroulé que pour une créature, sauf : **un seul jeton par personnage et par carte** (vérifié par la page, qui grise le bouton « Aria est déjà sur la carte », et par le serveur, `BoardToken#keep_one_token_of_a_player_character`, la carte verrouillée : deux clics simultanés ne passent pas), un clic le pose puis le lâche (Maj ne garde rien en main), et il est **montré aux joueurs** dès sa pose (`BoardToken.hidden_at_first?`). Seulement un personnage **terminé** (un brouillon : 404). **Dans l'éditeur d'une carte de table**, l'onglet Jetons liste d'abord les « Personnages des joueurs » (« Joué par joueur ») : poser un personnage ailleurs le **déplace** (`MapLayout#placePlayerToken`), montré au départ ; un dessin avec deux jetons du même personnage est refusé (`MapLayouts::TokensCheck`, `player_character_twice`). Un **compagnon** (`companion`) reste un jeton de créature : son contrôle par son joueur viendra avec les déplacements.
- Jeton : rond, rouge (ennemi), vert (PNJ) ou doré (personnage de joueur), avec ses initiales, ou **la photo du personnage** de joueur quand il en a une (découpée en rond), et un numéro en haut à droite. **Un jeton reçoit son numéro la première fois qu'il est montré** (`board_tokens.number`), dans l'ordre où le MJ les montre, et **le garde pour toujours**, même caché à nouveau ; un numéro n'est jamais redonné, même après un retrait (compteurs par carte et par personnage, `game_maps.token_counters`, `GameMap#take_token_number`). Le premier montré n'affiche pas de numéro, les suivants « 2 », « 3 »… (`BoardToken#shown_number`) : rien ne trahit un jeton jamais montré, et les numéros ne bougent pas sous les yeux des joueurs.
- **Le MJ voit en plus une lettre** en haut à gauche de chaque jeton (A, B… puis AA, `board_tokens.placement`, `BoardToken#letter`), **différente pour chaque jeton de la carte, quel que soit son personnage** (Gobelin A, Loup B, Gobelin C ; compteur de la carte, `game_maps.tokens_placed`), donnée à la pose, jamais redonnée et gardée, cachée ou non : elle lui sert à reconnaître un jeton caché, ou caché à nouveau. Les joueurs ne la reçoivent jamais. Un personnage de joueur n'en prend pas (sa photo ou son nom suffisent), ni de numéro.
- **Renommer un jeton** (PNJ ou ennemi seulement : le menu d'un personnage de joueur n'a pas « Renommer », et le serveur refuse son nom ; MJ seulement) : ce jeton seul prend ce nom (`board_tokens.name`, 60 caractères au plus), **qui remplace son numéro** (« Chef gobelin » plutôt que « Gobelin 3 ») ; ses initiales suivent. Le champ montre le nom du personnage en exemple ; vidé, le jeton reprend le nom de son personnage et son numéro. Envoyé en direct aux joueurs s'il est montré. **Limite connue** : la barre des combattants montre les personnages, pas les jetons, et garde donc le nom du personnage.
- **Les jetons en jeu** vivent dans la table `board_tokens` (qui portera aussi l'état de chaque combattant : PV, états, initiative), à part du dessin de la carte. **Ceux de l'éditeur y sont recopiés une seule fois**, la première fois que la carte va sur le plateau, avec l'état de départ choisi dans l'éditeur (`game_maps.tokens_copied_at`, `BoardTokenCopier`) ; ensuite la partie les garde là où elle les a laissés.
- **Une créature est cachée aux joueurs** à sa pose dans la salle, et par défaut dans l'éditeur. Chez le MJ, un jeton caché est estompé avec un œil barré. **Le MJ peut aussi cacher le jeton d'un joueur** (décision de Julien : un personnage qui se cache, part en éclaireur) : les autres joueurs ne le voient plus, **son propre joueur le voit encore, estompé avec l'œil barré**. Ce jeton part par **un flux propre à ce joueur** (`GameTableChannel`, public « participation » : seule la personne de cette participation l'écoute, `#game-room-board-own-tokens`, `BoardTokensSender`), jamais par le flux commun. **Un clic sur un jeton**, sans outil en main, ouvre un petit menu à côté de lui : « Montrer aux joueurs » ou « Cacher aux joueurs », « Renommer », « Retirer du plateau ». **Dans l'éditeur d'une carte de table**, le même clic (l'outil lâché d'un clic droit) ouvre « Caché aux joueurs au départ » / « Montré aux joueurs au départ » (clé `hidden` de chaque jeton du dessin, annulable comme un trait). D'autres états s'y ajouteront (PV, « à terre »...).
- **« Retirer tous les jetons »** (panneau Cartes, sous la carte du plateau, demandé d'abord) : ils ne reviennent pas sur cette carte.
- **En direct, sans redessiner la carte** : seules les données des jetons sont remplacées (`#game-room-board-tokens-player`, sans les cachés, par le flux de la table, `BoardTokensSender` ; `#game-room-board-tokens-game-master` dans la réponse au MJ), et seule la couche des jetons se redessine (`room_board_controller.js`, `renderBoardTokens`). Aussi envoyées quand un personnage est supprimé (un PNJ, ou un joueur retiré de la table : son jeton part chez les autres, `PlacedOnMaps`), quand un personnage posé change de nom, de genre ou de **photo** (aussi au MJ, par son flux), et quand la grille rétrécit dans l'éditeur, qui retire les jetons sortis de la grille (`GameMap`). Les jetons cachés d'un joueur partent par son flux à lui, seulement quand son personnage est touché, et à tous les joueurs quand la carte du plateau change. Un jeton présent à la fois dans les jetons communs et dans ceux d'un joueur (entre ces deux messages) n'est dessiné qu'une fois. **Limite connue** : si l'éditeur décale le dessin en changeant la taille de la grille, les jetons du plateau ne suivent pas ce décalage. La barre des combattants écarte les créatures cachées pour un joueur, mais ne suit pas encore en direct (au prochain chargement).
- **Déplacer un jeton** (décisions de Julien, 27 novembre) : **en le glissant**, à la souris ou au doigt. Le MJ déplace tous les jetons et **passe partout** (murs, cases bloquées), jamais sur un autre jeton ; un joueur déplace **le jeton de son personnage et ceux de ses compagnons** (`owner_character`), **n'importe quand** (le tour par tour n'est pas encore enregistré).
  - **Le jeton suit le pointeur pas à pas**, depuis sa case, sans jamais sauter (`map_editor/board_moves.js#walkTowards`) : pour un joueur, **un mur l'arrête**, dans les deux sens, et il glisse le long d'un mur qu'on longe en biais. Les murs sont ceux que dessinent les sols Salle et Pierre (`MapPassage#blocked_sides`), avec les cases bloquées (le vide et les zones peintes), envoyées au joueur en données cachées, jamais dessinées. Les murs posés à la main se traversent toujours (décision du 24 novembre).
  - **La diagonale** coûte une case quand les deux chemins autour de son coin sont libres, **deux quand elle contourne l'angle d'un mur**, et elle est refusée entre deux murs qui se touchent (`MapPassage::Steps#step_cost`, et son jumeau `stepCost`).
  - **Une bulle donne la distance** du chemin le plus court depuis le départ (`pathCost`, jamais le trajet du pointeur), **toujours en distance** : tout est compté en cases, affiché dans l'unité du modèle (`character_fields.grid` : 1,5 m en français, 5 ft en anglais, `GameTable#grid` ; une carte pourra plus tard donner la sienne). **Un fantôme** du jeton reste sur sa case de départ, pour celui qui glisse seulement.
  - **Au lâcher**, la place est envoyée (`GameTables::BoardTokens::MovesController`) ; les autres ne voient rien avant. Le serveur revérifie : pour un joueur, un chemin doit mener à la case (`BoardToken#arrival_for_a_player`, `MapPassage#path`), sinon 422 et le jeton revient. Les joueurs voient la nouvelle place, et le MJ aussi quand c'est un joueur qui bouge (par son flux).
  - **Lâché sur un ennemi caché**, que le joueur ne voit pas : le jeton s'arrête **sur la dernière case libre de son chemin**, sans erreur (décision : le joueur « se heurte » à l'obstacle, comme à une zone bloquante). **Limite connue** : cet arrêt trahit encore la présence de la créature, un joueur peut sonder les cases presque aussi bien qu'avec un refus. **À faire plus tard** : un événement de rencontre quand un joueur atteint un ennemi caché (le MJ prévenu, l'ennemi éventuellement révélé), avec les événements de jeu.
  - Échap, un second doigt (le zoom) ou le jeton déplacé par quelqu'un d'autre pendant ce temps annulent le glisser.
- **Limites connues** : un jeton ne se vise ni ne se déplace au clavier ; pas encore de limite de vitesse (elle viendra avec le vrai tour par tour, où la distance d'un joueur sera limitée à sa vitesse) ; la page du MJ ne suit que ses propres clics, sauf un personnage qui change de nom, de genre ou de photo, et les déplacements des joueurs ; ces envois ferment le menu d'un jeton s'il était ouvert.
- **À brancher (plateau de Julien)** : `feature/p1-board-map-tools`, le MJ modifie la carte en direct depuis « Outils de carte » (murs, portes, zones bloquantes) ; puis `feature/p1-npc-token-pictures`, une image par PNJ ou ennemi, partagée par tous ses jetons.

## Barre des combattants (bas)

Toujours là, 60 px de haut, à gauche du chat (contre le bord droit de 768 à 1023 px). Un portrait rond de 40 px par combattant : avatar d'un joueur, initiales d'une créature (rouge ennemi, doré PNJ), son numéro dans un coin (« 2 »), **anneau de ses PV** autour (jamais pour un joueur qui regarde une créature). Les portraits défilent quand ils ne tiennent pas ; le tour en cours est ramené au milieu.

### Les trois temps

1. **Hors du tour par tour** : les **joueurs seuls**, sans ordre. MJ : bouton **« Lancer le tour par tour »** (et non « combat » : on peut faire du tour par tour sans combat).
2. **La question** (fenêtre « Lancer le tour par tour ») : « Demander un jet d'initiative à toute la table ? »
   - **« Jet d'initiative »** : l'ordre suivra les résultats.
   - **« Sans jet »** : les joueurs font autrement ; l'ordre reste celui de la barre.
   - Un encadré explique que, dans les deux cas, on pourra changer l'ordre en faisant glisser un portrait (ou Alt + ← / →), puis valider.
   - Croix, Échap, clic à côté : rien ne se lance.
3. **La préparation** : le MJ place sa carte, ses ennemis et ses zones bloquantes. Les PNJ et ennemis **entrent dans la barre, cachés aux joueurs** (un œil barré sur leur portrait). Avec le jet : « Préparation · 2 joueurs en attente » puis « Préparation · initiatives lancées » ; les portraits des joueurs restent estompés jusqu'à leur jet. Sans jet : « Préparation ». Boutons **« Prêt »** (doré, l'action qui attend le MJ) et « Annuler » (retour hors du tour par tour).
4. **Les tours** (après « Prêt ») : les créatures deviennent visibles des joueurs ; l'ordre d'initiative (ou celui de la barre sans jet) ; « Tour N » (largeur fixe : la barre ne bouge pas quand le chiffre change) ; **contour doré** sur celui dont c'est le tour ; **« Tour suivant »** (le contour avance, le tour compte à la fin de la liste) ; **« Fin du tour par tour »**, demandé d'abord (« Mettre fin au tour par tour ? L'ordre et les tours seront effacés, les PV et les états restent. »), qui ramène hors du tour par tour.

### Ordre

- Chaque créature a **son propre portrait** (chaque gobelin le sien). Chacune a **son propre jet d'initiative**, même de la même sorte (décision du 26 novembre) ; à initiative égale, celles d'une même sorte se suivent.
- **Le MJ réordonne** (pendant les tours, et dès la préparation sans jet) : il **fait glisser un portrait** à la souris ou au doigt (au-delà de 6 px, le portrait suit le pointeur, à moitié transparent ; le relâcher n'ouvre pas sa fiche), ou **Alt + ← / →** sur un portrait. **« Valider le nouvel ordre ? »** est demandé ; « Annuler » remet l'ordre d'avant.

### Fiche rapide (au clic sur un portrait)

Au-dessus de la barre, une à la fois ; Échap ou un clic ailleurs la ferment. **Le MJ seulement**, **en ligne aussi** : un joueur ouvre son panneau « Ma fiche » depuis son portrait, les autres portraits n'ouvrent rien.

Pour le personnage d'un joueur (décision du 26 novembre : ce dont le MJ a besoin, et il ne change que ce qui sert à mener la partie) :
- En tête : le nom ; dessous, **classe, espèce et niveau** (« Barde · Halfelin · Niveau 3 ») ; puis, sur toute la largeur, **la CA dans une case dorée**, l'initiative, **la vitesse** et **la perception passive** (10 + Perception, écrite pour D&D comme la CA).
- **Points de vie** : − et +, « 21/21 », une barre ; **PV temporaires** (« PV temp. ») : − et + ; une perte prend d'abord sur les PV temporaires. **Bonus de CA** (MJ seulement) : − et +, de −10 à +10 (un sort, un objet magique), qui s'ajoute à la CA calculée, envoyé à la table (réglage `game_master_adjusts` du modèle, `CharacterVitals#adjust`).
- **Jets contre la mort**, à 0 PV seulement (`CharacterDeathSaves`, déclarés par le modèle) : trois pastilles de réussite, trois d'échec, puis « Lancer le jet » (le joueur pour le sien depuis « Ma fiche », le MJ pour tout joueur ; le serveur tire le d20 : 10 et plus une réussite, moins un échec, 1 deux échecs, 20 rend 1 PV), ou « Stable » (trois réussites), ou « Mort » (trois échecs). Le serveur applique aussi : un coup reçu à 0 PV compte un échec, un coup dont le reste après 0 atteint le maximum de PV tue sur le coup, et des PV retrouvés (soin, repos) effacent tout. Chaque issue a sa ligne dans le chat, pour toute la table. **Inspiration** : une pastille, dorée quand elle est accordée. **Enregistrés** (`CharacterVitals`, `GameTables::CharacterVitalsController` : le MJ pour tout joueur, un joueur pour le sien, 404 sinon) et **envoyés à toute la table** à l'instant (`GameTableChannel` : la valeur, la barre, l'anneau du portrait, l'Inspiration) ; le même bloc est dans « Ma fiche » du joueur. Tout est lu dans ce que le modèle déclare (`receives_damage`, `absorbs_damage_for`, un oui ou non `at_creation: false`), jamais par sa clé.
- **Jets de sauvegarde** : six petites cases, l'abréviation et le bonus, dorées quand maîtrisées.
- **« Donner le niveau 4 »** (MJ, demandé d'abord ; voir « Montée de niveau »), ou « Niveau 4 en attente des choix du joueur ».
- **« Repos court »** (MJ, demandé d'abord) : chaque ressource revient comme le modèle le dit (toutes, une seule, ou rien), et les emplacements de pacte. **« Repos long »** (MJ, demandé d'abord) : ce que le modèle déclare pour chaque champ (`on_rest` : PV au maximum, interrupteur éteint), plus toutes les ressources, les emplacements et les dés de vie ; enregistrés et envoyés à la table.
- Jamais la classe, les caractéristiques, les sorts ni la description : ils restent au joueur.

Pour une créature : « Ennemi » ou « PNJ », la CA et l'initiative ; ses PV, − et +, restent simulés.
- **« Ajouter un état »** : ouvre une fenêtre « Ajouter un état à Elowen » avec **les états du modèle et leur règle courte** (deux colonnes) ; un clic ajoute l'état et ferme la fenêtre. Les états choisis se rangent **sous le bouton**, en pastilles dorées ; un clic sur une pastille la retire **sans fermer la fiche**.
- **Emplacements de sorts** (joueur qui en a) : une ligne par niveau, un rond par emplacement, **plein quand il est dépensé**, « 1 sur 2 » à côté. Un rond vide dépense, un rond plein rend ; **enregistré** (`GameTables::CharacterSpellSlotsController` : le joueur pour le sien, le MJ pour tous), envoyé à la table, et une dépense s'écrit dans **le chat du MJ seul** (« Vu par vous seul · Mirelle dépense un emplacement de niveau 2… »). Nom et aide viennent du modèle (« Emplacements de pacte » pour un occultiste, qui reviennent aussi au repos court : `recovery_from`). Les mêmes ronds sont en tête du panneau « Sorts » du joueur.
- **Dés de vie** : « 2 sur 3 · d10 » et « Dépenser » (le joueur quand il veut, le MJ juge) : le serveur lance le dé de la classe + le modificateur des PV, rend les PV, l'écrit dans le chat pour tous (« Brunhild dépense un dé de vie (d8) : 2 +1 → 3 PV rendus. ») ; le repos long les rend tous (`CharacterHitDice`).
- **Ressources** de la classe et de la sous-classe, à leur niveau (Rage, Second souffle, Conduit divin, Imposition des mains…, déclarées par le modèle, effet `resources`) : une ligne chacune, ce qui reste (« 1/2 »), − pour utiliser (écrit dans le chat : « Brunhild utilise Second souffle : il en reste 1 sur 2. »), + pour rendre ; une réserve (Imposition des mains, points de concentration ou de sorcellerie) se dépense par montant, « Dépenser » ou « Rendre ». Enregistrées (`GameTables::CharacterResourcesController`), envoyées à la table ; le même bloc est dans « Ma fiche ».
- **Attaques** : nom et bonus, dés et type de dégâts, portée. Pour un joueur, celles des armes qu'il a équipées (`CharacterSheets::WeaponAttacks`).
- « Voir la fiche complète » : la fiche du joueur, ou la fenêtre du PNJ.

### Ce qui reste simulé, et comment le brancher

| Simulé aujourd'hui | Attendu |
|---|---|
| Initiative : le dernier jet du panneau Dés de chaque combattant, sinon un d20 tiré pareil à chaque chargement + modificateur de DEX (`CombatStrip`) | Plus de d20 simulé : « Prêt » fait lancer le serveur pour qui n'a pas lancé ; l'initiative enregistrée avec le combattant (son jeton) ; un modèle sans règle : pas de jet proposé |
| Jets des joueurs arrivant un par un dans la page du MJ | Chaque joueur reçoit en direct « Lancez l'initiative » avec un bouton ; le MJ voit qui a lancé ; « Prêt » fait lancer le serveur pour les retardataires |
| Préparation, ordre, tours, PV des créatures, états : dans la page du MJ seulement | Enregistrés (état de chaque **combattant**, c'est-à-dire de chaque jeton) et diffusés par `GameTableChannel` (flux de la table ; créatures en préparation : flux du MJ seulement) |
| Créatures : celles posées sur la première carte qui a des jetons | Celles posées sur la carte du plateau |
| Clés D&D en dur : `armor_class`, `class`, `species`, DEX pour l'initiative | Champs marqués par le modèle |

## Trois niveaux de données à ne pas confondre

1. **La bibliothèque** : le catalogue (bestiaire, objets) et les PNJ créés par le MJ ; la fiche complète, pour préparer.
2. **La fiche d'un PNJ ou d'un ennemi de la table** : sa copie dans `characters`.
3. **Le combattant en jeu** : un jeton du plateau, avec **ses** PV, **ses** états, **son** initiative. Seulement ce qui sert pendant un combat. L'état d'un combattant vit avec le jeton (décidé avec Julien : une ligne de `board_tokens` par jeton en jeu).

## Caméras (visio)

- **Une ligne en haut, centrée sur l'écran, sans carte autour** : une vignette 16:9 par personne de la table (MJ puis joueurs), chacune un petit îlot, avatar et nom (« Vous » pour soi, « MJ ») en attendant Jitsi. Le haut des vignettes est aligné sur celui des îlots.
- **Trois tailles** : 60 px de haut (celle des îlots), 90 ou 135 px. **Jamais de défilement** : quand elles ne tiennent pas, elles rétrécissent ensemble en gardant leur format ; **sous 60 px de haut, la ligne se replie toute seule** en un bouton « Visio » (60 px de haut), qui ouvre la visio au centre.
- Au survol ou au clavier, une petite pastille sous la ligne : « Visio », −, +, **visio au centre**, replier. Repliée : un bouton « Visio » de 40 px de haut, la hauteur des boutons, avec un petit chevron vers le bas (on comprend qu'il déplie), **sans « Bientôt »** (demande d'Anthony, 26 novembre ; le titre caché le dit encore aux lecteurs d'écran).
- **Visio au centre** : les vignettes prennent la place entre la barre d'outils, les îlots du haut et la barre des combattants, **posées sur le plateau, sans carte**, en rangées centrées de 320 px ; « Revenir en haut » ou Échap.
- Paramètres › Visio et son : « Afficher les caméras » (les cache entièrement) et « Taille des caméras ».
- **À brancher** : le conteneur de la visio garde un `id` fixe et `data-turbo-permanent` (règle du projet) : Jitsi s'installera dans `#game-room-video-places`. Donner à la salle Jitsi un nom impossible à deviner.

## Chat

- Bas droite, à partir de 1024 px. Bas par défaut (256 px avec son champ, 160 px au moins), **hauteur réglable** par la poignée du haut (glissée, ou flèches du clavier, Maj pour un grand pas), **repliable** (60 px de haut replié).
- Paramètres › Affichage : « Afficher le chat » le cache entièrement.
- **Fait** (`feature/p1-game-room-chat`) : **le fil de la table**, une seule table `chat_messages` (modèle `ChatMessage`) pour ce que la table lit dans son ordre : les **messages** tapés par chacun et les **événements** écrits par le serveur (pour l'instant « Le MJ a donné 3 × « Dague » à Aria. »). En arrivant, les **50 dernières lignes** ; ensuite, chaque ligne nouvelle arrive **en direct** chez tous (`GameTableChannel`). Les messages sont des **bulles** (décision, `feature/p1-chat-polish`) : ceux des autres à gauche (`surface-raised`), pseudo et heure au-dessus ; les siens à droite, en doré tonal (`primary-soft`) avec un contour doré fin, l'heure seule ; un message qui suit de moins de 5 minutes un message de la même personne n'a pas d'en-tête (regroupés) ; les bulles sont rectangulaires aux coins arrondis ; les événements sont mis en avant, encadrés sur toute la largeur, icône dorée. L'heure est celle de l'appareil du lecteur. **Le champ** est une zone de texte d'une ligne qui grandit jusqu'à 6 lignes : **Entrée envoie, Maj + Entrée va à la ligne** (dit aux lecteurs d'écran seulement) ; les retours à la ligne sont gardés. Un message : 1000 caractères au plus, écrit seulement par quelqu'un d'accepté à la table. Le fil ne se lit et ne s'écrit que par `ChatMessage.feed_of`, `.post` et `.record_event`.
- **Non lus** (`feature/p1-chat-polish`) : les messages des autres et les événements, jamais les siens. Chat replié : une **pastille dorée** dans son en-tête avec leur nombre (« 9+ » au-delà), le bouton dit « 3 nouveaux messages » aux lecteurs d'écran. Déplié : un trait doré **« Nouveaux messages »** avant le premier, et le fil va jusqu'à lui. Remonté dans le fil quand un message arrive : le fil ne bouge pas, un bouton **« Nouveaux messages ↓ »** en bas y ramène. Le dernier message vu est gardé **dans ce navigateur, par table** (`localStorage`, clé `game_room_chat_seen_<id>`) : en revenant dans la salle, ce qui est arrivé entre-temps est encore non lu ; lu sur un autre appareil, il reste non lu ici (le serveur ne suit pas la lecture). Chat caché par les Paramètres : rien ne s'affiche.
- **Un nouvel événement** : sa clé dans `ChatMessage::EVENT_KEYS`, son texte dans `GameRoomChatHelper::CHAT_EVENT_TEXTS` et `game_rooms.chat.events` (fr et en), et un `ChatMessage.record_event(table, :clé, valeurs)` là où l'action est faite. Un événement garde ses valeurs, pas son texte : chacun le lit dans sa langue en arrivant. **Limite connue** : une ligne reçue en direct est écrite dans la langue de celui qui a agi (rechargée, elle passe dans la sienne).
- **Ressources, emplacements, dés de vie** (`feature/p1-class-resources`) : événements `resource_used`, `resource_pool_used`, `hit_die_spent`, et `spell_slot_spent` (réservé au MJ).
- **Argent et jets contre la mort** (`feature/p1-armor-and-attacks`) : événements `money_given` et `death_save_success`, `_failure`, `_critical_failure`, `_revived`, `_stable`, `_dead`, `_hit` (`CharacterSheets::DeathSaveEvents`).
- **Jets de dés** (`feature/p1-game-room-dice`) : événements `dice_rolled`, `dice_rolled_by_game_master` et `initiative_rolled` ; un jet caché du MJ est une ligne `game_master_only`, envoyée sur son seul flux et laissée hors du fil des joueurs (`ChatMessage.feed_of(table, game_master:)`).
- **À brancher** : les actions de chacun (tour suivant, PV, états) comme événements. L'IA (commande /action, réponses) écrira aussi dans ce fil ; la vie technique d'un appel (statut, demande, JSON brut, vérification) ira dans une table à part, `ai_requests`, reliée à ses lignes du fil. Le MJ pourra **annuler une action** depuis le fil (un « Tour suivant » de trop, un jet, des PV changés...) : chaque action devra être enregistrée avec ce qu'elle a changé.

## Paramètres de la partie (fenêtre)

Rubriques : Participants (et lien d'invitation pour le MJ), Règles de la partie (MJ, si le modèle en a), Visio et son, Affichage (thème, déplier la barre au survol, afficher le chat, langue).

## Réglages gardés dans le navigateur

| Clé `localStorage` | Rôle |
|---|---|
| `game_room_toolbar_hover` | `off` : la barre ne se déplie plus au survol |
| `game_room_chat_height`, `game_room_chat_folded`, `game_room_chat_hidden` | Hauteur, repli, chat caché |
| `game_room_chat_seen_<id de la table>` | Dernier message vu du chat de cette table (non lus) |
| `game_room_video_size`, `game_room_video_folded`, `game_room_video_hidden`, `game_room_video_stage` | Taille, repli, caméras cachées, visio au centre |

`sessionStorage` : `game_room_panel:<adresse>` (le panneau ouvert, par onglet).

## Accessibilité (à garder en branchant)

- Chaque bouton à icône seule a son nom (`aria-label`) ; les portraits se nomment « Elowen, initiative 13 ».
- Fenêtres natives (`<dialog>`) : focus pris par la fenêtre, rendu au bouton à la fermeture, Échap et clic à côté ferment.
- Tout ce qui se fait à la souris se fait au clavier : barre dépliée au focus, réordonner par Alt + flèche, poignée du chat aux flèches.
- Pas d'animation si l'appareil en demande moins.

## Captures

Dans `docs/prototypes/salle-de-jeu/`, 1440 × 900, chacune en sombre (`-dark`) et en clair (`-light`), prises sur la table « Les Terres de Valdoria » du seed local (MJ : othna ; joueur : Brannoc) :

| Fichier | État |
|---|---|
| `01-mj-hors-tour-par-tour` | La salle du MJ au repos : îlots du haut, caméras, barre d'outils repliée, barre des combattants (joueurs seuls), chat |
| `02-mj-barre-depliee` | La barre d'outils dépliée au survol |
| `03-mj-panneau-cartes-carte-posee` | Panneau Cartes, une carte posée sur le plateau (« Retirer ») |
| `04-mj-placer-un-ennemi` | Panneau PNJ et ennemis, une créature en main (bulle de placement), un jeton posé |
| `05-mj-fenetre-tour-par-tour` | La question « Demander un jet d'initiative à toute la table ? » |
| `06-mj-preparation` | La préparation avec jet : un joueur en attente, créatures dans la barre, « Prêt » |
| `07-mj-tours-fiche-rapide` | Les tours : contour doré, fiche rapide d'Elowen (CA, PV, état, emplacement coché) |
| `08-mj-fenetre-des-etats` | La fenêtre « Ajouter un état » |
| `09-mj-donner-un-objet` | Panneau Objets et fenêtre « Donner » |
| `10-mj-visio-au-centre` | La visio au centre, pendant les tours |
| `11-mj-parametres-de-la-partie` | La fenêtre des paramètres de la partie |
| `12-joueur-salle` | La salle d'un joueur (Fiche, Dés ; sa place « Vous ») |
| `13-joueur-sa-fiche` | Son panneau « Ma fiche », ouvert depuis son portrait, « Modifier ma fiche » en bas |
| `14-joueur-ses-sorts` | Son panneau « Sorts » : DD, attaque, emplacements, puis les sorts (Mirelle, joueuse Isolde) |
| `15-joueur-ses-competences` | Son panneau « Compétences » : sauvegardes et compétences, maîtrisées ou non |
| `16-joueur-details` | Son panneau « Détails » : le reste de la fiche |
| `17-mj-panneau-des` | Panneau Dés du MJ : 1d20+5 avec avantage, le résultat sous « Lancer », le jet dans le chat |
| `18-joueur-panneau-des` | Panneau Dés d'un joueur (Brannoc) : le résultat de son jet d'initiative, la section Initiative |

Elles se refont par un script hors du dépôt (Selenium, Chrome sans fenêtre, sur le serveur local) ; à refaire quand la salle change.
