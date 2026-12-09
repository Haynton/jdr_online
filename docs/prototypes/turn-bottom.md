# Le bas de la salle pendant le tour par tour : design et optimisation

Notes de travail de la maquette `docs/prototypes/turn-bottom.html` (ouverte par un petit serveur local, `http://localhost:8765/turn-bottom.html`). La maquette et ces notes sont commitées depuis le 8 décembre (`docs/p3-turn-card-mockup`), pour l'équipe. **Rien de tout cela n'est codé dans l'application** : c'est une refonte prévue **après la démo du vendredi 11 décembre**.

## 1. Pourquoi : l'optimisation prévue

### Mesures (7 décembre)

- **Un « Tour suivant » prend environ 330 ms côté serveur**, en ligne comme en local. Presque tout ce temps sert à redessiner la barre des combattants **une fois par personne de la table** (le MJ et chaque joueur, même absent de la salle), pendant la requête du MJ.
  - En local, avec 5 joueurs : 6 barres dessinées, 272 ms sur 343 ; 203 requêtes SQL.
  - Barre du MJ : 30 ms, 78 à 82 Ko. Le MJ la reçoit deux fois : dans la réponse et par le flux.
  - Barre de chaque joueur : 13 à 20 ms, 38 à 47 Ko. Chaque joueur de plus ajoute environ 15 ms et 40 Ko.
  - Action Cable ne compresse pas ses messages.
- **Dans la barre du MJ** :
  - sa carte du milieu pèse 19 Ko (10 ms) ;
  - la fenêtre « +N » pèse 15 Ko ;
  - la liste des états pèse 23 Ko. Elle ne change jamais pendant une partie, mais elle est renvoyée à chaque tour.
- **Dans la barre d'un joueur**, sa propre carte pèse 13 Ko (15 ms). Le calcul des panneaux qu'elle propose (`GameRoomTools#missing_panels`) prend environ 6 ms par joueur.
- **La page d'un joueur lanceur de sorts** pèse 1,3 Mo au chargement : « Sorts » 447 Ko, le plateau 441 Ko, « Ma fiche » 367 Ko, les cartes de sorts 255 Ko. Seuls les panneaux du MJ se chargent à leur ouverture.

### Les correctifs, du plus sûr au plus risqué

1. **Calculer les combattants une seule fois par envoi** : **fait**, fusionné dans `main` (commit `02a7cb49`).
   - `CombatStrip::Roster` (`app/models/combat_strip/roster.rb`) lit une seule fois les personnages, les jetons et les valeurs de chaque combattant. `TurnByTurns::StripSender` le donne aux barres du MJ et de chaque joueur.
   - Gain : 134 → 102 ms pour les 6 barres (−24 %).
   - **Décision d'architecture à valider par Anthony** : le nouveau dossier `app/models/combat_strip/`.
2. **Charger la fenêtre « +N » à son ouverture** : branche `feature/p3-fighters-window-on-opening`, **vide, en pause**. Elle ne gagnerait que 12 Ko par barre, et encore moins avec la barre commune.
3. **Charger les panneaux lourds d'un joueur à leur ouverture** (« Sorts », « Ma fiche »), comme ceux du MJ.
   - Point délicat : un envoi en direct vers un panneau pas encore chargé ne doit rien faire.
   - Effet : sur l'ouverture de la salle, pas sur le temps d'un tour.
4. **Envoyer les barres en tâche de fond** : en dernier, seulement si besoin.
   - Rien de gagné pour les joueurs.
   - Risque d'ordre : une barre du tour N peut arriver après celle du tour N+1. Il faudrait un numéro de version sur la barre.
   - Il faudrait aussi `SOLID_QUEUE_IN_PUMA`.
- **Écarté** :
  - ne pas envoyer la barre aux joueurs absents : un joueur coupé quelques secondes passe pour absent ;
  - supprimer le double envoi au MJ : gain minime, et le flux sert à un MJ qui a deux onglets ouverts.

### La conception retenue pour la refonte (la vraie solution)

- **Une seule barre d'ordre pour tous les joueurs** : les portraits, la pastille « Tour 2 · X joue », le contour doré sur qui joue. Elle part **une fois sur le flux de la table**, pas une fois par joueur.
- **La carte d'un joueur ne part qu'à lui, et seulement quand elle change**. Au « Tour suivant », il y en a deux au plus : celle du joueur dont le tour finit et celle du joueur dont le tour commence.
- **Une barre du MJ légère** : des portraits et trois boutons, plus de carte de combattant. Elle ne change presque plus d'un tour à l'autre.
- **La liste des états est écrite une seule fois dans la salle**, au lieu de repartir à chaque tour. C'est un petit changement sûr, faisable à part.
- **Le coût d'un tour ne dépend plus du nombre de joueurs** : 4 dessins au plus, au lieu de 1 + un par joueur.
- **Fait le 9 décembre** (branche `feature/p3-turn-card-integration`) :
  - le bas d'un joueur est coupé en deux morceaux : sa carte (`game-room-turn-middle`) et la rangée de l'ordre (`game-room-turn-order`) ;
  - au « Tour suivant », la rangée et le nom de « X joue » partent **une fois sur le flux de la table** (`StripSender#to_players_on_a_new_turn`, dessinés pour une participation de personne, jamais enregistrée (`combat_shared_by_the_players?`)) ; chaque page rend son propre portrait cliquable (`own_portrait_controller.js`) ;
  - la carte ne part qu'à ceux dont elle change : le joueur dont le tour finit, celui dont il commence (personnage ou compagnon), un joueur lancé en route, et ceux sans place à eux dans l'ordre ;
  - la liste des états est écrite une seule fois dans la salle (`layouts/game_room`, `conditions_dialog_controller.js`) ; les sources possibles restent dans la barre, en `<template>`, copiées à l'ouverture ;
  - le rattrapage (`RoomResync`) redessine tout le bas, comme avant ; `TurnActionsSender` et `MovementSender` visent des morceaux de la carte, inchangés.
  - **mesure** (test jetable, 5 joueurs, 3 gobelins, en local) : envoi aux joueurs d'un « Tour suivant » 30,2 ms → 13,6 ms, 21,8 Ko → 17,8 Ko en tout ; le temps ne grandit plus avec le nombre de joueurs (seuls ceux sans place à eux reçoivent une carte à chaque tour).
- **Écarté : n'envoyer que « le tour a changé »** et laisser la page redessiner la barre. Toute la mise en place de la barre serait en double, en JavaScript.

## 2. Le bas de l'écran

### Joueur

- **La barre d'ordre est commune à tous** : des portraits dans l'ordre du round. Celui qui joue est entouré de doré, avec « joue », et ceux qui ont déjà joué sont plus pâles. Les créatures cachées n'y sont pas.
- **Sa carte se pose au-dessus de la barre, jamais dedans.**
  - **Son tour** : la carte complète sur deux lignes : ce qu'il reste du tour (actions non dépensées et mètres), CA et PV, des boutons nommés (l'icône, son nom dessous : Attaquer, Sorts, Actions, Objets, Ma fiche ; l'icône seule sur téléphone) et « Finir mon tour ».
  - **Hors de son tour** : une carte réduite sur une ligne (« Pip · Réaction disponible · 12 CA · 21 PV »), avec le livre « Ma fiche » et « Réagir ».
- **Sur téléphone**, la carte reste au-dessus de la barre.

### MJ

- **Plus aucune carte de combattant** : les portraits (avec une mini-jauge de PV, et un œil barré sur une créature cachée), puis **trois boutons empilés comme hors tour par tour** : « Agir » (doré tonal), « Demander un jet » et « Tour suivant ». Sur téléphone, les trois boutons sont sur une ligne.
- **« Agir »** :
  - quand une créature joue, il ouvre sa fenêtre d'action ;
  - quand un joueur joue, les créatures qui peuvent réagir clignotent d'un contour doré, et un clic sur un jeton ou un portrait ouvre leur réaction.
- La fenêtre d'action s'ouvre aussi par un portrait ou par un jeton. La fiche complète s'ouvre par le livre de cette fenêtre.

### Hors combat (8 décembre, idée d'Anthony : « Agir » reste)

- **Joueur** : ni ordre ni tour. Il ne reste que sa carte, sans économie d'actions ni « Finir mon tour », avec les mêmes boutons : Attaquer, Sorts (le paquet), Actions, Objets, et le livre « Ma fiche ». Une petite mention « Hors combat » s'y ajoute. Les fenêtres sont les mêmes qu'en combat.
- **MJ** : **les mêmes trois boutons** qu'en combat, « Lancer le combat » prenant la place de « Tour suivant ».
  - **« Agir »** ouvre la petite fenêtre « Agir · hors combat ». Elle a deux parties.
    - **« Faire agir »** liste les créatures du plateau, avec « caché » à droite pour un ennemi caché. Un clic sur la liste ou sur un jeton ouvre la fenêtre de la créature, avec ses attaques et ses actions, sans économie d'actions.
    - **« Pour la table »** propose trois choix :
      - **Repos** : « Repos court » ou « Repos long ». Chaque joueur choisit ensuite ses dés de vie, sur sa carte ;
      - **Expérience** : un nombre de PX avec − et +, puis « À chacun ». Un joueur qui passe un niveau le voit sur sa carte ;
      - **Montrer** : les jetons des créatures prennent des pointillés dorés. Un clic montre ou cache un jeton aux joueurs, avec une ligne au chat.
  - **« Demander un jet »** ne change pas.
  - **« Lancer le combat »** ouvre une petite fenêtre « Qui combat » :
    - les ennemis du plateau sont déjà cochés, et on y ajoute un compagnon ;
    - un ennemi caché garde sa place secrète dans l'ordre ;
    - **« Demander l'initiative »** passe en combat, et la fenêtre de « Demander un jet » suit les jets de chacun.
- **Sur téléphone** : les trois boutons sont sur une ligne, et la fenêtre se pose juste au-dessus.

## 3. Les fenêtres, en quatre familles

Le principe : **montrer seulement ce qui sert au bon moment**, des éléments **petits**, dans **notre DA**, et des fenêtres **qui se déplacent**. La DA des fenêtres :
- un titre de 40 px avec un trait dessous et un losange doré en son milieu ;
- des légendes en petites capitales de 10 px ;
- des tuiles avec leur petit losange, dorées une fois choisies ;
- des segments (Désav. / Normal / Avantage) avec le losange doré au bord du bas ;
- des cartes encadrées : un trait doré intérieur et les coins en escalier de la salle.

### A. J'agis : une petite fenêtre déplaçable

- **Une seule fenêtre de 320 px** pour Attaquer, Sorts, Actions, Objets et Réaction, sans onglets (les boutons nommés de la carte suffisent). En haut, en clair, **ce qu'il faut faire maintenant** (« Choisissez une arme. », « Cliquez sur le plateau une créature allumée. », « Bougez le pointeur autour de Pip… »).
  - **Place** : celle du MJ s'ouvre au-dessus de ses boutons, celle du joueur à gauche de sa carte (au-dessus de la carte, elle cachait les créatures visées).
  - **Déplacement** : elle se déplace par son titre et garde sa place pour les ouvertures suivantes.
  - **Téléphone** : elle ne se déplace pas, et prend toute la largeur au-dessus de la carte.
- **Les cibles sont les jetons**, jamais une liste dans la fenêtre (fait pour le joueur, et pour une créature le 9 décembre) :
  - une créature à portée s'allume en pointillés dorés, avec son étiquette de distance (« 4,5 m ») ; une créature trop loin reste pâle (« · trop loin ») ;
  - pour un soin, les alliés s'allument en vert ;
  - un clic sur le jeton choisit la cible, qui passe en rouge ;
  - la fenêtre ne dit que « Cliquez une créature allumée », puis le nom et la distance de la cible.
- **Une ligne par arme** (« Rapière ……… 1,5 m »), avec le toucher et les dégâts au survol.
  - Bénédiction, Fléau et le bonus sont repliés derrière « Bonus… ».
  - En bas, seulement « Attaquer » ou « Lancer » : la croix suffit pour annuler.
  - Ce que le tour a déjà dépensé est grisé, avec la raison.
- **Un état proposé avec l'attaque** (`TurnAttacks::TakenConditions`, déclaré par le modèle avec `taken_with_feature` ; aujourd'hui « Attaque téméraire ») :
  - **Place** : une tuile sous la légende « Avec l'attaque », juste au-dessus du dé qu'elle change. Elle n'est jamais repliée derrière « Bonus… » : c'est une capacité de classe qu'on prend souvent.
  - **Cochée** : elle dit ce qu'elle coûte, d'après la description de la capacité (« les attaques contre vous ont l'avantage jusqu'à votre prochain tour »). Le dé passe en avantage, avec la raison dans sa légende (« Dé · par Attaque téméraire »).
  - **Prise avec l'attaque** : une ligne dans le chat (« Pip prend Attaque téméraire. »), puis une pastille « Téméraire » sur la carte du joueur, son effet au survol. Elle n'est plus proposée tant qu'il l'a.
- **Sorts : le paquet de la salle**, pas une liste qu'on fait défiler (sinon on perd le charme des mini-cartes).
  - **Le paquet** : la pile des mini-cartes au-dessus de la carte du joueur. Elle ne montre que les sorts **préparés**. Une carte qu'on ne peut pas lancer pâlit, avec sa raison à son pied (« Action utilisée », « Plus d'emplacement »).
  - **Une seule rangée d'intercalaires**, avec les emplacements restants en losanges, jusqu'au **niveau 9** :
    - sans carte choisie, un intercalaire montre la pile de son niveau ;
    - une carte choisie, il dit l'emplacement qui sera dépensé, et un intercalaire plus haut lance le sort plus fort ;
    - les niveaux trop bas ou sans emplacement pâlissent.
  - **La carte choisie ouvre la même fenêtre qu'une attaque**, à la même place : son nom et son école dans le titre, ce qu'il faut faire, le sort en une ligne (« Action · Constitution DD 13 · 2d8 tonnerre ») avec son texte derrière « Détails », l'emplacement dépensé, la cible ou la zone, « Lancer ». « ‹ Autre sort » et la croix rangent la carte dans le paquet.
  - **Les zones sur le plateau** :
    - cube, sphère ou cône (le cône s'oriente avec le pointeur autour du lanceur) ;
    - posées d'un clic, dans la limite de la portée, et les créatures prises dedans s'allument, les alliés touchés aussi ;
    - **une zone de concentration reste sur le plateau** (en doré) jusqu'à sa fin.
    - Cela suppose **d'extraire des catalogues la forme, la taille et la portée de chaque sort** : c'est l'idée « Sorts lancés sur la carte » de CLAUDE.md, pour après la démo.
  - **Téléphone** : pendant la visée, la fenêtre se replie en une barre (« Modifier » / « Lancer ») pour libérer le plateau. La pile du paquet se cache une fois un sort choisi.

### États et défenses d'un combattant (8 décembre, côté MJ)

- **Dans la petite fenêtre d'action, jamais une grande fenêtre** : aujourd'hui, `_conditions_dialog` (640 px) et `_damage_defenses_dialog` (560 px) cachent le plateau.
- **Sur la page d'accueil de la fenêtre**, sous les actions et les PV :
  - les états en pastilles (« Effrayé · Aldaran » quand il a une source), leur règle au survol, une croix pour les retirer, « + État » au bout de la ligne ;
  - « Défenses » repliées sur une ligne qui résume (« Défenses · Résiste : poison », ou « Défenses : aucune »), qui ouvre leur page ;
  - le portrait de la barre porte un petit rond doré à gauche, avec le nombre d'états (leurs noms au survol).
- **« + Ajouter » change la page de la fenêtre**, sans en ouvrir une seconde (même principe que la carte d'un sort) :
  - les états du modèle en tuiles sur deux colonnes, ceux déjà pris grisés ;
  - la règle de l'état choisi s'affiche dessous, dans un encadré ;
  - en bas, « Retour » et « Ajouter ».
- **Un état qui a une source** (Charmé, Effrayé, Agrippé : `has_source` du modèle) : le bouton devient « Choisir sa source », puis « cliquez sur le plateau la créature qui en est la source ».
  - Les jetons s'allument comme pour une cible ; un clic ajoute l'état.
  - « Sans source » reste possible.
  - Une ligne part dans le fil : « Gobelin est effrayé (par Aldaran). », et « … n'est plus … » quand on le retire.
- **La page des défenses : une seule liste** (refaite le 8 décembre ; avant, trois groupes répétaient les 13 types de dégâts, et la page défilait). Une ligne par type, et à droite trois cases qui disent **ce que la défense fait aux dégâts** : « ½ » résiste, « 0 » immunisé, « ×2 » vulnérable (la légende en haut, le sens complet au survol). Un type n'a qu'une défense à la fois : en choisir une retire l'autre, recliquer la retire. Le type qui en a une passe en gras ; résiste et immunisé en doré, vulnérable en rouge. Une défense donnée par l'espèce reste cochée et grisée, avec « espèce » après le nom. Les 13 lignes tiennent sans défiler (23 px chacune), sur ordinateur comme sur téléphone.
  - Un clic allume ou éteint, et c'est enregistré aussitôt (« Enregistré dès le clic » au pied).
  - Une défense donnée par l'espèce ou un objet est allumée et ne se décoche pas, avec sa raison dessous (« Donnée par son espèce : poison. »).
  - La page défile dans la fenêtre (340 px au plus).
- **Téléphone** : même fenêtre au-dessus de la barre ; les jetons au-dessus restent cliquables pour la source.

### Donner un objet ou de l'argent (8 décembre)

- **Plus de grande fenêtre « Donner »** : aujourd'hui, `_item_handover_dialog`, `_item_gift_dialog` et la fenêtre de la bourse font 440 px au milieu, avec une liste de noms. Le don passe dans la petite fenêtre (famille A).
- **Joueur**, depuis l'onglet « Objets » de sa petite fenêtre :
  - en haut, la **bourse** (po, pa, pc, chacune de son métal) avec « Donner » à droite ;
  - un objet choisi qu'on a en nombre (une potion, pas « Prendre l'arbalète ») : « Donner » au pied, à côté de « Utiliser », comme « Bonus… » pour l'attaque.
- **La fenêtre devient « Donner »**, jamais une seconde fenêtre :
  - pour l'argent, la pièce (celles à zéro grisées), puis « Combien » (− / +, jusqu'à ce qu'on a) ;
  - « À qui » : **le receveur se choisit sur le plateau**, comme une cible. Ceux à portée de don (une case autour, vus : `HandOverReach`) s'allument en vert ; les autres pâlissent avec leur distance (« 4,5 m · trop loin »). Personne à côté : « approchez-vous de qui doit le recevoir » ;
  - un objet « arrive dans son sac : ni équipé, ni harmonisé » ;
  - au pied, « Retour » et « Donner ».
- **Le MJ**, hors combat : « Donner » rejoint Repos, Expérience et Montrer dans « Agir » (deux colonnes).
  - « Un objet » (le catalogue de la table, avec une recherche ; la magie, Sans magie / +1 / +2, seulement pour ce qui peut en porter) ou « De l'argent » (la pièce, puis le montant de 5 en 5).
  - « À qui » : un ou plusieurs, joueurs **et** créatures, cliqués sur le plateau sans limite de distance (pointillés dorés, comme « Demander un jet »). « Tous les joueurs » d'un clic. Les choisis en pastilles, retirés par leur croix.
  - « Donner », ou « Donner à chacun » à plusieurs.
  - La fenêtre s'ouvre **à côté** des boutons, pas au-dessus : il faut voir les jetons.
- **Pendant un combat**, le MJ donne depuis le panneau « Objets » (grande fenêtre, famille D), qui ouvre la même petite fenêtre « Donner ».
- **Une fois donné** : « + Potion de soins » ou « + 10 po » en bulle sur le jeton de chaque receveur (3 s), une ligne au chat (« Le MJ donne 10 po à Aldaran, Mirelle, Pip et Elowen. »). La fenêtre se ferme.
- **Téléphone** : la même fenêtre au-dessus de la carte ou des boutons ; les jetons au-dessus restent cliquables.
- **Pendant son tour, donner prend l'interaction du joueur** (décision d'Anthony du 8 décembre ; règle de D&D : tendre un objet), un objet comme de l'argent :
  - la fenêtre le dit (« Prend votre interaction de ce tour. ») et le don la dépense ;
  - l'interaction déjà dépensée, les deux « Donner » sont grisés (« Interaction utilisée » au survol, une ligne sous la bourse) ;
  - hors combat, donner est libre ;
  - **à coder** : le serveur le vérifie (`GameTables::OwnItemGiftsController`, `PurseGiftsController`, par l'économie du tour), aujourd'hui il ne compte rien.

### Le déplacement pendant son tour (8 décembre)

- **Ce qui ne change pas** (déjà dans la salle, `feature/p3-move-within-speed`, `feature/p3-reachable-cells`, `fix/p3-token-walk-trail`) : on glisse son jeton ; les cases hors de portée s'assombrissent avec un liseré doré au bord de ce qui reste ; une bulle dit « 3 m · reste 3 m » ; un fantôme reste au départ ; le jeton s'arrête au bord de la zone ; la règle des pas (diagonale 5-10-5) est comptée par le serveur.
- **Avec la nouvelle carte et les petites fenêtres** :
  - **La barre « Déplacement » de la carte** dit ce qui reste (« 3 m sur 9 m ») et baisse au lâcher.
  - **Une fenêtre ouverte s'efface pendant le glisser** (transparente, sans réagir aux clics) : le plateau est à voir. Les étiquettes de distance des cibles se cachent pendant ce temps.
  - **Au lâcher, elle reste ouverte et ses distances sont recalculées** : après un pas, la rapière atteint le Gobelin et la cible s'allume. Pas besoin de fermer « Attaquer » pour bouger.
  - **« Foncer »** ajoute une vitesse à la barre (« 12 m sur 18 m »), comme `TokenMovement#allowance_cells`.
  - **Hors de son tour**, le jeton ne se saisit pas (« Pas votre tour » au survol).
  - **Hors combat**, la zone n'est qu'une indication (plus claire, bordée de pointillés), sans limite.
- **Le MJ** glisse n'importe quel jeton, sans limite.
  - Au tour d'une créature, la zone de ce qui lui reste s'affiche en indication, et ce qu'elle dépense baisse dans sa fenêtre (« 3 m sur 9 m »), sans jamais l'arrêter.
  - Un glisser n'ouvre pas la fenêtre du jeton ; un clic, oui.
  - Il voit le dernier trajet d'un pion de joueur : le fantôme au départ, le chemin en pointillés et les mètres à côté de l'arrivée (à côté plutôt qu'au-dessus : au-dessus, ils tombaient sous le jeton voisin).
- **Téléphone** : le même glisser sur le plateau réduit, au-dessus de la carte.
- **Dans la maquette** : pas de murs ni de chemin calculé (distance à vol d'oiseau en cases) ; l'alternance des diagonales ne continue pas d'un déplacement à l'autre. Dans la salle, le serveur les compte.

### La fin du tour par tour (8 décembre)

- **Aujourd'hui** : toute la pastille « Tour 2 · … joue » du MJ est le bouton, et ouvre une question au milieu (« Mettre fin au tour par tour ? L'ordre et les tours seront effacés, les PV et les états restent. »).
- **La pastille reste le bouton**, mais ouvre **une petite fenêtre juste au-dessus d'elle** (même DA que les autres) :
  - ce qui reste : « L'ordre et les tours s'effacent. Les PV, les états et les sorts maintenus restent. » ;
  - **« Vaincus »**, s'il y en a : une case « Retirer Gobelin et Gobelin 2 du plateau », non cochée (sinon ils restent à terre, pour qu'on les fouille) ;
  - **« Expérience »** : une case « Donner de l'expérience à la table », cochée quand il y a des vaincus, avec le montant proposé d'après le bestiaire (50 PX par gobelin), réglable (− / + de 25), et « 25 PX à chacun » ;
  - au pied, « Continuer » (referme sans rien changer) et « Finir le tour par tour ».
- **Quand tous les ennemis sont à terre** : les vaincus pâlissent (gris) sur le plateau et dans la barre, et la pastille du MJ dit « Tous les ennemis sont à terre » en pointillés dorés qui respirent. Elle invite, sans finir d'elle-même (un ennemi peut se relever, un autre arriver).
- **Après** : tout le monde passe hors combat (la barre des combattants s'en va, chaque carte dit « Hors combat »), les fenêtres et demandes en cours se ferment, le déplacement et l'économie d'actions sont remis à zéro.
  - Au chat : « Fin du tour par tour. », « Gobelin et Gobelin 2 quittent le plateau. », « 100 PX pour la table : 25 à chacun. »
  - « + 25 PX » en bulle sur le jeton de chaque joueur.
- **Téléphone** : la même fenêtre, au-dessus de la pastille et de la barre.
- **À coder plus tard** : l'expérience proposée suppose que le bestiaire donne la valeur de chaque créature (le FP et ses PX) ; sinon, la case reste vide, à remplir par le MJ.

### Les renforts (8 décembre, côté MJ)

- **Aujourd'hui** : au bout de la barre, la petite carte « Hors combat » (l'œil barré et leur nombre) ouvre leur liste, avec « Ajouter » sur un jeton et « Placer » sur un joueur sans jeton (`docs/salle-de-jeu.md`, « Renforts »).
- **Un « + » en pointillés dorés au bout des portraits du MJ** (« Ajouter au combat »), grisé quand il n'y a plus personne à ajouter. Il ouvre **une petite fenêtre juste au-dessus de lui** (même DA que les autres), en trois groupes :
  - **« Sur le plateau, hors du combat »** : les jetons posés qui ne sont pas dans l'ordre (« caché » s'il l'est). Le bouton dit **« Ajouter »** : il rejoint aussitôt ;
  - **« Du bestiaire de la table »** : une créature qui n'a pas encore de jeton (« à placer ») ;
  - **« Joueurs sans jeton »** : le personnage d'un joueur (« Lise · à placer »).
  - Pour une créature ou un joueur, le bouton dit **« Placer »** : la fenêtre devient « Placer Ogre · Cliquez une case libre du plateau. » avec « Retour », le pointeur devient une croix, et un clic sur une case libre pose le jeton.
- **Un jeton caché** propose une case **« Le montrer aux joueurs »** (cochée), « sinon, il prend sa place en secret » : décoché, il entre dans l'ordre sans apparaître (l'œil barré sur son portrait), pour une embuscade. **Décision d'Anthony du 8 décembre : la case reste.** La règle change : aujourd'hui, un jeton caché quitte l'ordre ; demain, un jeton ajouté caché garde sa place dans l'ordre, invisible des joueurs (ni portrait ni jeton chez eux), jusqu'à ce que le MJ le montre. **À coder** : `TurnByTurns::Visibility` ne retire plus de l'ordre un jeton entré caché par cette fenêtre.
- **Où il se glisse** (la règle d'aujourd'hui) : parmi ceux qui n'ont pas encore joué ce tour, selon son jet, jamais avant celui qui joue. Une ligne de la fenêtre le dit.
  - **Une créature** : le serveur lance ; son portrait prend sa place, avec son jet en pastille dorée 3 secondes chez le MJ, puis elle s'efface.
  - **Un joueur** : son portrait attend au bout de la barre, pâli, « attend » au-dessus ; son joueur lance dans sa fenêtre (« Tour suivant » lance pour lui s'il tarde). Le jet arrivé, le portrait glisse à sa place et montre son jet 3 secondes.
- **Téléphone** : la même fenêtre, empilée au-dessus de la barre ; le « + » est au bout de la barre qui défile.

### PV temporaires et états qui durent, sur un portrait (8 décembre)

- **Aujourd'hui** : le portrait porte la barre des PV et le nombre d'états ; les PV temporaires et la concentration ne se lisent que dans la fenêtre (« En jeu », fiche rapide), et un état n'a pas de durée.
- **Sur le portrait, des marques, pas du texte** (il fait 44 px) :
  - **PV temporaires** : une part dorée (`brass`) au bout de la barre des PV. La barre se mesure alors sur PV + temporaires quand ils dépassent le maximum. Vus là où les PV le sont : le MJ pour tous, les joueurs pour les personnages des joueurs.
  - **Concentration** : une baguette dans un rond doré, en haut à droite. Le MJ la voit sur tous ; les joueurs sur les personnages et les compagnons, jamais sur une créature du MJ.
  - **États** : le nombre, en bas à gauche, comme avant.
- **Une petite bulle au survol ou au focus** (au toucher sur téléphone, pour un portrait qui n'ouvre rien) dit le détail, juste au-dessus du portrait, sans clic :
  - le nom, puis « PV 28 / 31 + 4 temporaires » (quand les PV se voient) ;
  - « Se concentre sur Marque du chasseur » ;
  - chaque état avec sa durée : « Empoisonné · prend fin à ce tour » (en doré), « Aveuglé · encore 10 tours », « Marqué · tant que Elowen se concentre ».
  - Elle remplace l'info-bulle du navigateur (`title`), qui ne disait que le nom.
- **Dans la fenêtre du MJ** : « +4 temp. » en pastille à côté des PV, la ligne « Concentration · Marque du chasseur » sous eux, et la durée sur chaque état (« Empoisonné · fin à ce tour », « Aveuglé · 10 tours »).
- **Ajouter un état** demande sa **durée** : « Sans durée » (par défaut), « 1 tour », « 1 minute » (10 tours). Une ligne le dit : « Compté au tour de sa source ; le fil dit quand il prend fin. » Le fil : « Gobelin est aveuglé pour 1 minute. »
- **Un état tenu par un sort de concentration** (« Marqué » par la Marque du chasseur d'Elowen) prend fin avec la concentration : le fil le dit.
- **À coder plus tard** : la durée d'un état et l'effet tenu par une concentration vont dans `play_state` (« effets qui durent », voir « Rangement des données d'un personnage »). Le serveur compte les tours au début du tour de la source (ou de celui qui le subit, sans source), retire l'état à zéro et l'écrit dans le fil. Un état sans durée reste tel qu'aujourd'hui.

### B. On me demande : une petite carte dorée, pas une fenêtre modale

- **Concerne** un jet demandé par le MJ, l'initiative, une réaction proposée et les jets contre la mort.
- **Forme** : une carte de 288 px au-dessus de la carte du joueur, avec le contour doré qui respire doucement, le cadre et les coins. Elle se déplace par son titre.
- **Le plateau reste visible.** La carte ne part qu'avec la réponse. Le résultat reste dans la carte jusqu'à « Fermer ».
- **Sur téléphone**, elle remplace la fenêtre d'action et se pose au-dessus de la carte.
- **Exception : les jets contre la mort** restent au milieu, la salle voilée. C'est le moment du personnage, il n'y a rien d'autre à faire. La carte du joueur montre alors « À terre · inconscient » et 0 PV en rouge.
- **Côté MJ (8 décembre)** :
  - **Qui est attendu se voit sur son portrait et son jeton** : des pointillés dorés qui respirent, « attend » au-dessus du portrait, et une bulle « attend » sur le jeton. Ce n'est jamais une fenêtre au milieu.
  - **La petite fenêtre au-dessus des boutons du MJ suit la réponse** :
    - un jet demandé et l'initiative passent par la fenêtre de « Demander un jet », déjà envoyée : une ligne par joueur, « attend » puis la valeur, avec « Lancer pour eux » ;
    - une réaction : « Gobelin attaque Pip · 17 contre CA 12 », « attend sa réaction » et le bouton « Continuer sans » ;
    - les jets contre la mort : « Pip est à terre », avec les losanges des réussites et des échecs, et « Lancer pour lui ».
  - **La réponse arrive en bulle sur le jeton du joueur** (« Sauvegarde · 17 : réussi », « Mots cinglants · −4 : raté »). Elle part seule après 4 s, et s'écrit dans le chat. La fenêtre passe à « Pip a répondu » avec « Fermer ».
  - Une nouvelle demande efface la bulle de la réponse précédente.

### Dégâts reçus et concentration (8 décembre)

- **Chez le joueur touché** :
  - les PV baissent sur sa carte, et le chiffre rougit un instant ;
  - « −7 perforants » s'affiche en rouge sous son nom, sur sa carte, à côté des PV qui baissent, et une ligne au chat (le MJ, lui, voit la bulle sur le jeton) ;
  - **aucune fenêtre** : il n'y a rien à faire.
- **Un sort maintenu se voit sur sa carte**, sur la carte complète comme sur la carte réduite : « Concentration · Lueurs féeriques », avec un lien « Finir ». Le joueur sait ce qu'un coup peut lui coûter.
- **Touché pendant qu'il se concentre** : la sauvegarde arrive aussitôt, en petite carte dorée de la famille B. On y lit « Sauvegarde de Constitution », « 7 dégâts : 10 ou plus pour garder le sort », « +1 Constitution », « DD 10 », puis « Lancer 1d20 + 1 ».
  - Le DD est calculé par le serveur : 10, ou la moitié des dégâts s'il est plus grand.
  - **Ratée**, le sort prend fin, et sa zone quitte le plateau. La ligne de concentration quitte la carte.
- **Chez le MJ** :
  - sa carte de résultat au milieu (famille C) ;
  - si le joueur se concentre, sa sauvegarde est attendue comme une demande : pointillés sur son portrait et son jeton, et la petite fenêtre « Pip se concentre · Lueurs féeriques · DD 10 », avec « Lancer pour lui ».

### C. Le jet : la fenêtre de dé du site, le toucher puis les dégâts (refait le 8 décembre, remarque d'Anthony : « les dégâts c'est dans une autre fenêtre »)

- **Chez celui qui lance seulement**, la fenêtre de jet du site (`attack_rolls/_roll_window`) au milieu du plateau, 300 px : le cadre des cartes (trait doré, coins en escalier), l'éventail, qui lance (« PIP »), l'arme et sa cible (« Rapière », « contre Gobelin »), sa croix.
- **Le dé est celui du site** (`DieShapesHelper`, `shared/_die`), 100 px. Ce qu'il donne n'apparaît qu'une fois le dé arrêté, à une place gardée pendant qu'il roule (la fenêtre ne change pas de taille) : le calcul (« 20 + 5 = 25 »), le résultat, puis « Dégâts : 2d8 + 3 » et **« Lancer les dégâts »**.
- **Les dégâts roulent dans la même fenêtre** : « Dégâts · Rapière », leurs dés (des d8 de 84 px), le calcul et ce qu'ils font, puis **elle part seule** (3,5 s, ou au clic suivant). La croix la ferme à tout moment.
- **Les mots du site** : le MJ lit la CA et les PV perdus (« Touché : 25 contre une CA de 12. Coup critique : les dés de dégâts sont lancés deux fois. », « 12 dégâts tranchants (coup critique). Pip perd 12 PV. »), un joueur seulement ce que son attaque a fait (« Coup critique ! », « 14 dégâts perforants (coup critique). ») : il ne voit pas les PV d'une créature.
- **Critique** : le d20 se remplit d'or et le résultat passe en doré, sans halo autour de la fenêtre.
- **Chez les autres** : aucune fenêtre devant leur plateau. Le résultat se lit sur les jetons, en bulles (« Épée longue · 14 · touché », « −6 » en rouge), qui partent seules après 4 s. Il reste écrit dans le chat.
- **Le MJ** a la même fenêtre quand il lance pour une créature.

### D. Je lis ou je prépare : une grande fenêtre au milieu

- **La fiche** (onglets « En jeu », « Fiche », « Inventaire ») s'ouvre par le livre de « Ma fiche », sur la carte complète comme sur la carte réduite, ou par le livre de la fenêtre d'action du MJ.
  - **Forme** : 760 px, au milieu, avec le cadre doré et les coins. Un voile léger ne couvre que le plateau.
  - **Le tour reste visible** : la fenêtre s'arrête toujours au-dessus de la barre et de la carte, et la barre reste par-dessus le voile.
  - **Une demande (B) ou un résultat (C) passe devant elle.**
  - **Elle ne se ferme jamais d'elle-même** : la croix, Échap ou un clic sur le voile.
  - **Téléphone : plein écran, avec une bande du tour à son pied** (décision d'Anthony du 8 décembre). Elle est discrète quand un autre joue (« Tour 2 · Mirelle joue »). Quand c'est mon tour, elle passe au doré tonal, respire, et affiche « À vous de jouer » avec le bouton « Revenir au plateau ». Côté MJ, la même bande dit « Au tour du Gobelin ».
- **« Demander un jet » est l'exception, petit et déplaçable (324 px)**, parce que le MJ choisit à qui en cliquant les jetons : les joueurs ont un pointillé doré, en trait plein une fois choisis.
  - **Choisir** : « À qui » en pastilles, avec « Toute la table ».
  - **Le jet** : Caractéristique, Sauvegarde, Compétence ou Dés libres, puis le jet lui-même en tuiles.
  - **Les réglages** : la difficulté avec − et +, ou « Sans DD », puis le mode.
  - **En bas** : l'œil pour un jet secret et « Demander à N ».
  - **Une fois envoyé, la même fenêtre suit les réponses** : une ligne par joueur, « attend », puis le résultat réussi ou raté contre le DD que seul le MJ voit. En bas : « N en attente » et « Lancer pour eux », puis « Tout le monde a lancé » et « Fermer ». Chaque réponse s'écrit dans le chat, sauf pour un jet secret.
  - **Place** : elle s'ouvre au-dessus des boutons du MJ. Sur téléphone, elle tient au-dessus de la barre.

### Les grandes fenêtres du MJ (8 décembre)

- **Aujourd'hui** : la barre d'outils à gauche (Carte, Biblio., Dés) ouvre des panneaux de 360 px, un à la fois ; une créature ouvre sa propre fenêtre de 720 px ; les réglages de la table sont une autre fenêtre.
- **Une seule grande fenêtre, « Préparer la partie »**, dans le cadre de la fiche (famille D : au milieu, cadre doré, voile léger sur le plateau, la barre du tour par-dessus, jamais fermée d'elle-même). Ses pages : Personnages, Objets, Cartes, Rencontre, Référence. **Sur ordinateur, pas d'onglets** (décision d'Anthony du 8 décembre : ils faisaient doublon avec la barre) : la fenêtre porte le nom et l'icône de la page ouverte. **Sur téléphone**, où la barre n'a qu'un livre, les onglets restent.
- **La barre d'outils reste à gauche, rangée comme celle du site** : la carte (Cartes, **Éditeur de carte**), un trait, la bibliothèque (Personnages, Objets, Rencontre, Référence). **Plus d'engrenage** : les réglages sont dans « Paramètres », en haut à droite (voir plus bas). Elle ouvre la fenêtre **directement sur sa page** ; la page ouverte est dorée. Elle reste au-dessus du voile : c'est **la seule façon de changer de page** sur ordinateur. La même icône referme la fenêtre.
- **L'éditeur de carte est celui du site, tel quel** (remarque d'Anthony du 8 décembre : « l'éditeur était bien sur le site » ; un premier essai l'avait remplacé par un bandeau en haut, qui tombait sur les caméras). « Éditeur de carte » (la pioche de la barre) ouvre le mode du site :
  - **à gauche, sa barre d'outils**, ses noms au survol : Annuler, Rétablir, Déplacer la carte, Pivoter (R), Retirer objet, Gomme, Pinceau 1×1 (un appui passe à 2×2 puis 3×3), Zoomer, Dézoomer, Afficher toute la carte. Sur une carte en image, Pivoter, Retirer objet et Gomme s'effacent ;
  - **à droite, le panneau** (320 px, sous Paramètres et Quitter, jusqu'en bas) : « Construire » (la recherche, puis Sols, Murs, Mobilier, Décors, Nature qui se replient, puis Zones bloquantes ; sur une image, la zone de dépôt de l'image et Zones bloquantes) et « Mise en scène » (Personnages des joueurs, PNJ et ennemis, Bestiaire, Événements et pièges) ;
  - **en bas, à gauche du panneau, sa barre** : « Éditeur de carte · Les joueurs verront vos changements quand vous terminerez. » (puis « Changements pas encore montrés aux joueurs »), « Dessiner | Utiliser une image », « Grille − 24 + × 18 cases », « Annuler » (demandé d'abord s'il y a des changements) et « Terminer » ;
  - le chat, la barre des combattants et le zoom du haut s'effacent ; **les caméras restent**, recentrées entre la barre d'outils et le panneau ;
  - **sur téléphone**, comme sur le site : Annuler et Terminer, la façon et la grille en haut sur toute la largeur, Paramètres et Quitter cachés, la barre d'outils seule en bas (sans zoom), le panneau dans un tiroir ouvert par la pioche, avec sa poignée, refermé dès qu'un outil est choisi.
  - **Seul changement proposé au site** : « Déplacer la carte » prend les quatre flèches (`move`) au lieu de la main (décision d'Anthony : plus jamais la main). À faire dans `game_rooms/_map_editor` (`shared/icons/hand`).
  - **Dés** reste à part (petit, de la famille A).
- **La barre d'outils du MJ se déplie au survol avec ses noms**, comme celle du site.
- **Personnages** : « PNJ et ennemis » ou « Bestiaire », la recherche, « Créer ».
  - « Dans le combat » : une ligne par créature (avatar, nom, « Humanoïde · FP 1/4 · Empoisonné, Marqué », CA et PV, « +4 » temporaires), et « Fenêtre », qui ouvre **sa fenêtre dans la même grande fenêtre**, avec « ‹ Personnages » au-dessus du nom pour revenir.
  - « Hors du combat » : ce qui attend, sur le plateau ou sans jeton (le « + » de la barre les fait entrer) ; « Vaincus (n) » plié au pied.
  - Bestiaire : chaque créature avec son FP et ses PX, « Ajouter à la table » (elle attend « Hors du combat »).
- **Objets** : la recherche, « Créer », des pastilles (Tout, Armes, Armures, Potions, Magiques, Matériel), une ligne par objet (nom, ce qu'il fait, prix). **« Donner » déplie la ligne** : « À qui ? Il arrive dans son sac : ni équipé, ni harmonisé. », les joueurs en pastilles (plusieurs possibles), puis « Donner à 2 ». Au chat : « Le MJ donne Potion de soins à Mirelle. »
- **Cartes** : les cartes de la table en vignettes, « Sur le plateau » sur celle qui est posée, avec « Modifier » (la fenêtre se ferme, l'éditeur s'ouvre sur le plateau) ; « Poser » sur les autres ; « Importer depuis Mes cartes ».
  - **Pendant le tour par tour, « Poser » est grisé** (décision d'Anthony du 8 décembre) : « Finissez le tour par tour pour poser une autre carte : chaque jeton appartient à sa carte. » Un jeton est rangé avec sa carte (`BoardToken belongs_to :game_map`) : changer de carte en plein combat laisserait l'ordre sans jetons. « Modifier » la carte posée reste possible.
- **Rencontre** : la difficulté du combat pour la table (« 100 PX · sous le seuil faible »), une barre avec les seuils du modèle (Faible, Modérée, Élevée pour 4 personnages de niveau 3), les créatures du combat avec leurs PX, « Du bestiaire ».
  - **Déjà dans l'application** : les seuils et les PX par FP sont déclarés par le modèle (`encounters`, `xp_by_rating`, lus par `EncounterBudget`), et l'onglet disparaît quand le modèle n'en a pas (`GameRoomTools`, `encounter`). Avec « Rencontre lue sur le plateau » (réglage « Partie », allumé par défaut), les ennemis posés comptent d'eux-mêmes, cachés compris.
- **Référence** : « Règles » (les états et leur règle) ou « Prix », avec la recherche.
- **La fenêtre d'une créature** ouverte depuis « Personnages » montre la sienne : PV, CA, ses états avec leur durée, sa concentration, ses attaques ; « Fiche » ses caractéristiques, ses attaques et ses traits ; « Inventaire » ses armes en main. Celle d'un joueur garde les capacités et la ressource de sa classe.
- **Une seule entrée « Paramètres », en haut à droite** (remarque d'Anthony du 8 décembre : « le réglage est en double pour le MJ » ; il y avait l'engrenage de la barre d'outils **et** « Paramètres » du haut). Une fenêtre à part, pas une fenêtre de lecture : **ni cadre doré, ni intercalaires**, mais la mise en page des Paramètres (barre de titre « Paramètres » et sa croix, menu des rubriques à gauche, la rubrique à droite avec son titre et sa phrase), 760 px de large comme la fiche (à 820, elle passait sur le chat).
  - **Pour le MJ, deux groupes** dans le menu : « La table », les rubriques d'aujourd'hui (`TableSettingsSections` : Général, Joueurs, Personnages, Progression, Partie, Fonctions IA « Bientôt »), puis « Pour moi » : « Visio et son » (afficher les caméras, ma vignette, leur taille, le volume) et « Affichage » (thème, barre d'outils dépliée au survol, chat, animation et son des dés). **Dans la salle, elle s'ouvre sur « Partie »**, les règles qui comptent en jouant.
  - **Pour un joueur** : Participants, Visio et son, Affichage ; elle s'ouvre sur « Participants ».
  - « La table » : enregistré dès le clic, et dit au chat de la table. « Pour moi » : sur cet appareil seulement, rien au chat. Cacher puis remontrer les caméras les rend à leur taille.
  - Elle garde la place des grandes fenêtres (au milieu, sous les caméras, au-dessus de la barre du bas, jamais fermée d'elle-même) ; ouvrir un onglet de « Préparer la partie » la ferme, et l'inverse.
  - **Téléphone** : plein écran, les rubriques en rangée qui défile sous le titre, **la rubrique ouverte ramenée au milieu de la rangée** (« Partie » était hors de l'écran), sans « Visio et son » (pas de caméras sur téléphone), la bande du tour au pied.
- **Un onglet sans contenu n'apparaît pas** (la règle d'aujourd'hui, `GameRoomTools`) : « Plateau libre » n'a ni Objets, ni Rencontre.
- **Téléphone** : la barre d'outils n'a qu'un bouton (le livre, en haut à gauche) ; la fenêtre prend l'écran, les intercalaires défilent, chaque ligne met CA et PV sous le nom, « Fenêtre » en icône, et la bande du tour reste à son pied.
- **Chargement** : chaque onglet se charge à son ouverture (comme les panneaux lourds d'aujourd'hui, `RoomPanelsHelper::LOADED_ON_OPENING`).

### Le haut de la salle : la visio et ses îlots (8 décembre, remarque d'Anthony : « tu ne prends pas en compte les caméras »)

La maquette n'avait pas le haut de l'écran. Il est maintenant celui du site, et tout le reste se place par rapport à lui.

- **Ce qu'il y a en haut, à partir de 768 px** (`game_rooms/_top_bar`, `_view_tools`, `_video`) :
  - le zoom à gauche (+, −, toute la carte), seulement avec une carte posée, caché pendant l'édition de la carte ;
  - Paramètres et Quitter la partie à droite ;
  - les caméras au milieu, une vignette par personne de la table (16:9, 107 px de large, 60 px de haut, le MJ d'abord), avec l'avatar, le nom de la salle (« Vous » et « MJ » pour soi), le point vert de qui est dans la salle et l'anneau doré de qui parle ;
  - la pastille de la visio sous les caméras : Rejoindre, puis micro, caméra, masquer ma vignette, quitter ; − et + pour la taille, la visio au centre, replier. Elle reste affichée tant qu'on n'a pas rejoint l'appel, sinon elle n'apparaît qu'au survol.
- **Ce qui change de place, maintenant que la visio est dessinée** :
  - **Les grandes fenêtres** (la fiche, « Préparer la partie », Paramètres) commencent sous les caméras **et la place de leur pastille**, à 12 px, même quand on est dans l'appel : la pastille apparaît au survol, au-dessus de tout, et tombait sur le titre de la fenêtre. Elles raccourcissent si les caméras grandissent, et **finissent 12 px au-dessus de ce qui est le plus haut en bas**, la carte du tour du joueur comprise (elle passait 56 px sous la fiche ; un ancien calcul ne regardait que la barre, sans les caméras). Ex. caméras grandes, au tour du joueur : de 164 à 662 px. **Les caméras restent au-dessus du voile** : en appel, on continue de voir la table en lisant une fiche.
  - **Une petite fenêtre (famille A) ne monte jamais sous les caméras**, ni à son ouverture, ni quand on la glisse.
  - **Le chat ne grandit pas jusqu'aux caméras** : sa poignée s'arrête 16 px sous elles (70 % de l'écran au plus, comme sur le site).
  - **Les notes de la maquette** ont quitté le milieu du haut.
  - **La bande « À vous, Pip », la carte du résultat et les jets contre la mort** restent au milieu, sous les caméras même grandes (vérifié : rien au-dessus de 317 px).
- **La taille des caméras** (− et +, ou Paramètres › Visio et son) : 107, 160, 240 ou 320 px de large. Six personnes ne tiennent pas en 240 px dans la largeur laissée (320 px gardés de chaque côté) : elles rétrécissent ensemble, jamais de défilement. Repliées, il reste un bouton « Visio » de 40 px ; cachées par les Paramètres, rien.
- **La visio au centre** prend le plateau entre la barre d'outils, le haut, la barre du bas et le chat, en rangées centrées, jusqu'à « Revenir en haut ». **Une fenêtre ouverte passe devant elle** (dans la maquette, la fenêtre d'action passait dessous : corrigé).
- **Sur téléphone, pas de caméras**, comme sur le site : Paramètres et Quitter en haut à droite, le reste ne bouge pas.
- **Passe de finition du 8 décembre** (demande d'Anthony : « les emplacements où s'ouvrent les fenêtres, les textes qui dépassent ») : chaque fenêtre ouverte, MJ et joueur, ordinateur et téléphone, caméras éteintes, petites, grandes, repliées et au centre, vérifiée par un relevé de ce qui sort d'une fenêtre ou de l'écran et de ce qui se chevauche. Corrigé : la pastille « +4 temp. » qui sortait de la fenêtre d'un personnage (la ligne CA et PV se resserre, et passe à la ligne s'il le faut), le texte de la fiche qui débordait sous son cadre (il s'arrête dans le cadre et défile), le motif des coins repris de `shared/_window_frame` (double angle en escalier, trait à 6 px du bord), et les points ci-dessus. Puis, sur les remarques d'Anthony : le nom de la carte du tour respire (6 px avant les pastilles) ; les boutons Attaquer, Sorts, Actions, Objets, Ma fiche passent de 50 × 44 à 56 × 48 (les libellés touchaient les bords ; la carte et le paquet de sorts passent à 456 px), « Finir mon tour » reste à 40 px, centré (à 48 px, aligné sur eux, il écrasait la carte) ; **les dés sont ceux du site** (voir C) ; **les intercalaires des niveaux de sorts** tiennent sur une ligne de 32 px (« Mineurs », « Niv. 1 ◆◆◆◇ »), aussi larges que leur contenu, sans la bande vide qui barrait la carte ; **au-delà de trois niveaux d'emplacements** (jusqu'aux 9 niveaux d'un lanceur de niveau 17), ils se partagent la largeur, le chiffre au-dessus de ses losanges (38 px), « Mineurs » gardant sa largeur ; **au-delà de quatre emplacements** à un niveau (règle maison, autre jeu), le compte « 5/6 » remplace les losanges ; vérifié à 456 px et à 374 px (téléphone), cas « Règle maison » dans la barre de la maquette ; **les cartes de sort** font 100 px : le mot le plus long du SRD en français (« Communication », 79 px à 10 px) tient sans coupure dans le cadre, l'école est écrite en minuscules (« Transmutation » entière, 61 px), le nom va jusqu'à trois lignes au-dessus du coût ; **les cartes « On demande » s'ouvrent au centre du plateau libre** (entre les caméras et la barre du bas, sur ordinateur comme sur téléphone, sans jamais chevaucher la carte du joueur), leur bouton centré, **sans « Entrer mon dé »** (décision d'Anthony : les dés entrés à la main restent dans le panneau « Dés ») ; « Demander un jet » et « Demander l'initiative » prennent **le d20 du site** (`shared/icons/_d20`) au lieu des deux dés ; **le pied des petites fenêtres n'est plus une bande** (plus de trait ni de losange, le losange reste à la tête) : le bouton est la dernière ligne de la fenêtre, 9 px de moins et moins lourd. **Un trait fin revient seulement quand le contenu au-dessus défile** (on ne voyait plus où s'arrêtait la liste). Les icônes de la carte sont celles du site : le grimoire pour Sorts, le sac d'aventurier pour Objets, le masque pour Ma fiche (`GameRoomHelper::PANEL_ICONS`). **« Retour » devient un bouton** : le chevron dans un losange doré de 12 px, comme ceux des fenêtres (il se remplit d'or au survol ; un premier essai à 16 px faisait trop gros), au lieu d'un lien doré nu ; même bouton pour « Autre sort ». « Enregistré dès le clic » prend une coche verte.
- **Les états sur la carte du joueur** (question d'Anthony : « rage, concentration… ») : une seule ligne d'étiquettes sous le nom, à fond plein et coins de 6 px (pas des pastilles bordées, qui se confondaient avec les losanges de ce qui reste du tour). D'abord ce que le joueur entretient et peut finir, en doré avec une croix : la concentration (« Concentration Lueurs féeriques »), la rage (prise depuis « Actions », décision du 9 décembre), une attaque téméraire prise ; puis ce que le MJ a posé, avec sa source et sa durée (« Empoisonné Gobelin · 2 tours »), la règle au survol. **Trois au plus, puis « +2 »**, qui ouvre « Ma fiche » où tout est listé : la carte ne grandit que d'une ligne (30 px). La même ligne sur la carte compacte (pendant le tour d'un autre) et hors combat. Elle remplace la ligne « Concentration » et l'étiquette collée au nom. Réglage « Mes états » dans la barre de la maquette (aucun, deux, cinq). Restent voulus : en mode « Visio au centre », les fenêtres passent devant la vidéo ; sur téléphone, les grandes fenêtres prennent l'écran.
- **À vérifier sur le site en codant** : le panneau ouvert du site (`game_room_panels_controller.js#fitPanel`) se place déjà sous ce qui est en haut de sa colonne ; la grande fenêtre de la refonte devra lire la même hauteur (celle de la ligne des caméras, pastille toujours comprise).

### Qui passe devant qui (de bas en haut)

1. le plateau, puis la visio quand elle est au centre ;
2. les petites fenêtres (A, « Demander un jet ») ;
3. le voile de lecture ;
4. la grande fenêtre de lecture ;
5. la barre d'outils, les îlots du haut et les caméras (en haut) ;
6. la barre et la carte du joueur ;
7. le voile des jets contre la mort ;
8. la carte d'une demande (B) ;
9. la carte du résultat (C).

## Relecture UX du 8 décembre (demande d'Anthony : « afficher seulement les informations dont on a besoin au bon moment »)

Partie jouée dans la maquette comme joueur puis comme MJ, comparée à la salle du site. Les cinq premières corrections sont faites dans la maquette :

1. **Une seule façon d'agir.** Attaquer ouvrait une petite fenêtre à gauche, Sorts un paquet au-dessus de la carte, et un sort choisi une grande carte à gauche avec un long texte. Maintenant, tout ouvre la même fenêtre, à la même place (à gauche de la carte), avec le même déroulé : choisir, viser, valider. Le paquet de sorts reste la liste des sorts. Essayé puis écarté : la fenêtre au-dessus de la carte, qui cachait le jeton du joueur, justement là d'où part un sort de zone.
2. **Le début de mon tour se voit** : une bande « À vous, Pip » au milieu du plateau pendant deux secondes, puis la carte brille deux fois (sans mouvement si l'appareil en demande moins). En visio, on regarde les visages, pas l'anneau d'un jeton.
3. **La fenêtre « Agir » du MJ commence par ce que la créature peut faire** (économie, déplacement, actions), puis CA et PV, les états, et les défenses repliées sur une ligne. Hors de son tour, plus de « Ce n'est pas son tour » : seulement ses valeurs.
4. **Les boutons de la carte du joueur ont leur nom sous l'icône** sur ordinateur, et la fenêtre n'a plus d'onglets qui les répétaient.
5. **Ce qu'il faut faire est en haut de la fenêtre**, en texte normal sur fond doré tonal, au lieu d'une petite ligne en bas.

6. **Le chat est celui du site** (demande d'Anthony) : une île basse en bas à droite (320 px, 256 px de haut), sa hauteur réglée par la poignée du haut ou les flèches, des bulles pour les messages (les siens à droite, en doré tonal, un message privé avec son cadenas), des lignes encadrées pour les évènements (une ligne réservée au MJ avec l'œil barré, « Vu par vous seul »), « Nouveaux messages », et le champ toujours là (Entrée envoie, Maj + Entrée passe à la ligne). Il remplace la grande colonne vide de la maquette.
7. **Les sorts cachaient trop le plateau** (remarque d'Anthony) : la pile se replie dès qu'une carte est choisie, sur ordinateur aussi ; seuls les intercalaires des emplacements restent, et la fenêtre du sort est à gauche. Les mini-cartes passent de 96 à 84 px, les intercalaires de 48 à 40 px. Au moment de viser, il ne reste au-dessus de la carte que la rangée d'intercalaires.

8. **La carte de mon tour tient en deux lignes au lieu de quatre** (demande d'Anthony : « comment optimiser ça aussi ») : le portrait, le nom et **ce qu'il me reste** (« ◇ Action ◇ Bonus ◇ Réaction · 6 m »), avec CA et PV à droite ; puis les boutons nommés et « Finir mon tour ». Ce qui est dépensé quitte la carte au lieu d'être barré. La barre de déplacement est retirée : le plateau montre déjà où le jeton peut aller. La classe, le niveau et la Perception passive attendent dans « Ma fiche ».
9. **Un bouton de la carte se grise quand tout ce qu'il propose coûte ce qui est déjà dépensé** (décision d'Anthony du 8 décembre). Après une attaque, Attaquer, Actions et Objets se grisent, et leur info-bulle dit pourquoi (« Objets : action et interaction déjà utilisées »). Sorts reste ouvert tant qu'un sort se lance par l'action bonus. Hors combat, rien ne se grise. Une attaque dépense l'Action (dans la maquette, elle ne la dépensait pas).

10. **La pastille « DD gardé par le MJ » est retirée** de la carte d'un jet demandé : le joueur n'a rien à faire d'un DD qu'il ne voit pas. La carte garde ce qui change son jet (« Avantage », « +2 »).
11. **Le coup reçu s'affiche sur ma carte**, en rouge sous mon nom (« −7 perforants »), à côté des PV : en bulle sur mon jeton, il était à moitié caché par ma carte et par la sauvegarde de concentration posée au-dessus. Le MJ garde la bulle sur le jeton.

12. **Plus jamais l'icône de la main** (décision d'Anthony du 8 décembre) : « Agir » et le bouton « Actions » prennent l'éclair (`zap`), « Donner » le paquet cadeau (`gift`).

Reste de la relecture, à trancher :
- garder les petits panneaux du site (Personnages, Objets, Dés) pour ce qui se fait vite, la grande fenêtre seulement pour lire ou préparer ;
- donner au joueur le panneau Dés du site et l'accès à son inventaire ;
- garder les grands chiffres de la carte du site (CA, DD des sorts, passive, PV) ;
- sur le site, la baguette des boutons « Lancer Bouclier » et « Lancer » déplaît à Anthony (`game_rooms/_reaction_prompt`, `board_tokens/reactions/_spells`, `game_rooms/_spell_deck_big_card`).

## La carte du tour repensée (essai du 8 décembre, **validé par Anthony le 8 décembre**)

**Décision** : cette carte remplace la carte du tour décrite plus haut, et la main de sorts remplace le paquet de sorts de la salle. C'est elle que la refonte codera après la démo. **Sa fiche de passage** (mesures, composants du site, envois en direct, décisions D1 à D9 d'Anthony) est dans `turn-card-handoff.md` ; la maquette porte ses étiquettes `data-spec`, relevées par `spec_measure.js`. Ce qui suit est l'état validé ; les mesures de la fin de la section l'emportent sur les premières.

Anthony a jugé la carte du tour « mal pensée » sur quatre points : les états ressemblent à des boutons, les ressources n'y sont pas, trop de boutons de même poids, et le choix par catégorie puis par niveau. Une première idée (choisir par la réserve dépensée) a été écartée : elle recréait ces défauts et cassait sur les règles (Attaque supplémentaire, Fougue, réactions hors de son tour). L'essai part de six contraintes ; il est dans la barre de la maquette, « Carte du tour : Essai », à côté de la carte actuelle.

1. **Un état ne se clique jamais.** Action, Bonus, Réaction, Interaction et le déplacement sont une ligne de lecture sous le nom : un losange plein et un mot, sans cadre ; dépensé, losange vide et texte gris. Même ligne dans la fenêtre de la créature qui joue, côté MJ.
2. **La carte a la même forme du niveau 1 au niveau 20** : **146 px de haut sur ordinateur, 162 px sur téléphone**, avec ou sans états (ligne réservée, voir plus bas), mesurés au niveau 3, au niveau 17, en règle maison et avec un nom de 60 caractères. Les quatre verbes ne changent pas et se grisent quand plus rien en eux ne peut se payer. La main des sorts est décrite plus bas (« La main et le grimoire »).
3. **Une seule forme pour les ressources** : un libellé et « reste/maximum », en lecture seule, en tête de la main qui les dépense (« Emplacements 1 4/4 · 2 2/3 … 9 1/1 » en tête des sorts ; « Inspiration bardique 3/4 » en tête des actions). Le niveau d'emplacement se choisit dans la fenêtre du sort, parmi ceux qui restent (« Niv. 3 3/3 », « Niv. 4 1/3 »…, grille de 4).
4. **« Finir mon tour » a une place fixe**, à droite des verbes, même taille ; quand plus rien ne peut se payer, il prend un contour doré. « Ma fiche » s'ouvre par le portrait (voir « Le bas de ma carte, affiné »).
5. **La carte ne grandit pas** : les ressources sont dans la main, qui n'existe que quand elle est ouverte.
6. **Hors combat**, ni réserves ni « Finir mon tour », mêmes verbes et même main.

**La main et le paquet** (choisi par Anthony le 8 décembre sous le nom « la main et le grimoire », après trois propositions refusées et un tour des jeux vidéo ; revu le même jour sur ses remarques : grande carte au mauvais format, « grimoire » qui ne va pas à une magie innée, cartes qui cachaient la fenêtre du sort, grimoire pas assez central, ensemble « un peu fouillis » ; puis la liste qui défile préférée à la grille de cartes) :
- **La main** : le joueur garde au plus **8 sorts en main**, **en rangée droite** au-dessus de sa carte, **10 px entre deux cartes, 16 px entre la rangée et ma carte** (ni inclinaison ni arc, demande d'Anthony), posée sur le plateau, sans cadre ni bandeau. Elle s'étend sur 944 px au plus (8 sorts et « Grimoire », 9 cartes) pour qu'aucune carte ne cache le nom de sa voisine. Un sort qu'on ne peut plus payer reste pâli, la raison à son pied. **La main s'efface dès qu'un sort est choisi** (la fenêtre du sort est sa carte, rien ne la couvre) et revient avec « Autre sort ».
- **Le détail d'un sort** : au survol (après 220 ms), sa grande carte grandit depuis la petite, posée sur son pied. **Formats du site** (vérifiés dans le code, la maquette avait 41/52 partout) : petite carte en 41/50, 96 × 117 px (`SpellDecksHelper::DECK_CARD_CLASSES`) ; grande carte au format tarot 7/12, 232 × 398 px (`BIG_CARD_CLASSES`, comme la grande carte de l'étape Sorts) : école et niveau, incantation, portée, durée, effet, texte jusqu'à 12 lignes. Pas sur téléphone, où choisir le sort ouvre sa fenêtre.
- **« Grimoire »** (décision d'Anthony du 8 décembre, après « Mes sorts » : **finalement le mot « grimoire » et l'icône grimoire du site**, celle de « Sorts », `GameRoomHelper::PANEL_ICONS` ; « paquet » avait été jugé peu joli) est la dernière carte de la main, « 17 préparés ». Il s'ouvre **au milieu du plateau libre** : à gauche, la liste qui défile de tous les sorts préparés, par niveau, chaque titre de niveau avec ses emplacements (losanges jusqu'à 4, « 5/6 » au-delà) et collé en haut pendant le défilement ; chaque ligne a le losange de son école, son nom, son coût et sa portée (ou la raison qui l'empêche), et un rond pour la mettre en main ou l'en retirer (doré coché quand elle y est, grisé quand la main est pleine). **À droite, à côté de la liste et non dedans, la grande carte** du sort sous la souris ou le clavier, au format tarot, posée seule sur le plateau comme une carte de la table (remarque d'Anthony : pas tout dans de grands panneaux). La liste (340 px) et la carte (232 px) occupent moins de 600 px au milieu : le plateau reste visible autour. En tête, « Ma main » et 8 losanges. Un sort se lance d'un clic sur sa ligne, même hors de la main ; la liste garde sa position quand on met un sort en main. Une grille de cartes a été essayée puis écartée par Anthony. Échap, la croix ou « Paquet » le ferment.
- **Les emplacements** ne sont plus en bandeau au-dessus de ma carte : ils sont au titre de chaque niveau dans le paquet, et dans la fenêtre du sort, où se choisit le niveau.
- **Sur téléphone**, la main est une rangée qui défile, le paquet en tête (à portée du pouce) ; le paquet ouvert prend tout l'écran, la liste seule (pas de survol ; choisir un sort ouvre sa carte).
- **À trancher par Anthony avant d'écrire du code** : où ranger la main de chaque joueur. Proposition : dans `play_state` du personnage (rangement décidé le 6 décembre, voir CLAUDE.md), sous une clé générique (`hand`, la liste des sorts en main), sans nouvelle colonne ; la main de départ serait les premiers sorts préparés.

**École d'une petite carte** : à 96 px, « ENCHANTEMENT » était coupé avec l'espacement des lettres du site (0,12 em, `game_rooms/_spell_deck_card_face`) ; à 0,06 em, les huit écoles tiennent. **Même défaut sur le site**, à corriger avec la salle.

**Le bas de ma carte, affiné** (remarques d'Anthony : « encore trop grossier », « Finir mon tour vraiment trop gros ») : les quatre verbes sont des mots sur un rail `field`, comme le sélecteur de thème du site (choix de 30 px, le choisi en pastille `surface` cerclée d'or) ; sur téléphone, icônes seules dans le même rail. « Finir mon tour » a la même forme et la même hauteur que le rail (36 px, coins de 8 px comme `rounded-lg` du site, une pilule à côté d'un rectangle faisait bizarre), au contour `line` ; il ne prend la plaque `primary` que quand plus rien ne peut se payer. Le rail et le bouton tiennent sur une ligne (15 px de marge à 1512 px). **« Ma fiche » s'ouvre par mon portrait**, comme dans un jeu : un petit badge masque dans son coin bas gauche le dit, un anneau doré au survol, « Ma fiche » en info-bulle et pour les lecteurs d'écran ; la ligne du nom ne porte plus de bouton.

**Nom long et états, au pire** (demande d'Anthony : « avec le maximum de caractères autorisé ») : nom de **60 caractères**, le maximum de `Character::NAME_MAX_LENGTH` (« Brunehilde-Aurore Éléonore de Montfaucon-Saint-Valéry du Lys », réglage « Mon nom » de la barre de la maquette), cinq états et une concentration. Avant correction, le nom passait sur deux lignes et les états aussi : la carte grandissait de 142 à 188 px et la main montait d'autant sur le plateau. Maintenant **la carte garde sa hauteur quoi qu'il arrive** (142 px sur ordinateur) :
- le nom tient sur **une ligne**, coupé par « … », entier au survol et pour les lecteurs d'écran ; la pastille « Tour 2 · … joue » coupe aussi le nom (200 px au plus) ;
- les états tiennent sur **une ligne** : trois au plus, **deux quand la concentration est là** (son étiquette est longue), puis « +N » qui ouvre Ma fiche. Quand la place manque (téléphone), c'est le détail qui cède (« Immobilisati… », « Gobelin · 2 t… »), jamais le nom de l'état ni « +N » ; la concentration cède avant les autres. Le sort de concentration est entier au survol ;
- vérifié à 1512 px et 374 px, en clair et en sombre : rien ne dépasse de la carte.

**La ligne des états est réservée** (remarque d'Anthony : « la hauteur va bouger avec les états ») : la carte du tour garde la ligne même vide, avec « Aucun état » en `muted`. Un état qui arrive ou qui finit ne fait plus bouger ni la carte ni la main au-dessus : 146 px sur ordinateur, 162 px sur téléphone, de zéro à cinq états.

**Le rail des verbes ressort davantage** (question d'Anthony : « comment le faire ressortir un peu plus ») : 40 px comme les boutons du site (choix de 34 px, texte de 12,5 px), un trait intérieur à peine visible (`field-line` à 25 %, celui du sélecteur de thème), le verbe choisi en doré tonal (`primary-soft`, texte `primary-soft-ink`, contour `chosen-line`) au lieu d'une pastille `surface`. « Finir mon tour » passe aussi à 40 px. Les icônes ne reviennent pas sur ordinateur : il faudrait environ 70 px de plus, la ligne n'en a que 53 de libre.

**Fenêtre du sort** (remarques d'Anthony) : les cases « Niv. 2 2/3 » tiennent toujours sur une ligne (elles passaient à deux lignes, le niveau choisi en gras surtout) ; « Autre sort » se clique sur tout son texte : la boîte du bas de l'écran (`#bottom`, la main et ma carte), plus large qu'elles, couvrait le pied des fenêtres. Seuls la carte et la main prennent maintenant le pointeur.

**Taille de la scène** : la maquette simule maintenant l'écran d'Anthony, un MacBook Pro 14 pouces (1512 × 982 points), moins la barre des menus et celles du navigateur : **1512 × 860** (avant, 1440 × 900, plus haut que son écran).

**Hors de mon tour et à terre** (8 décembre, **validé par Anthony le 8 décembre** ; recommandation acceptée : la version « Essai » ne couvrait que mon tour et hors combat, et l'ancienne carte compacte de 54 px restait quand un autre jouait ou quand j'étais à terre) : **la carte garde la même forme dans les trois situations**, 146 px sur ordinateur et 162 px sur téléphone. Elle ne grandit ni ne rétrécit au changement de tour. Même tête (le portrait qui ouvre Ma fiche, le nom coupé par « … », CA et PV), même ligne d'états réservée ; seuls la ligne des réserves et le pied changent :
- **Un autre joue** : la ligne des réserves dit « ◆ Réaction disponible » (losange vide et gris, « Réaction utilisée », une fois dépensée) ; le pied montre qui joue (sablier doré, « Mirelle joue », « ? joue » pour une créature cachée) et **« Réagir »** à la place de « Finir mon tour », même forme (bouclier ; doré tonal quand sa fenêtre est ouverte, grisé quand la réaction est utilisée). Pas de main de sorts : elle n'est là qu'à mon tour ou hors combat.
- **À terre** : la ligne des réserves devient « ◆ À terre · inconscient » en rouge (`error-ink`), les PV « 0 » en rouge, le portrait grisé ; le pied montre les jets contre la mort (« Réussites ◆◆◇ Échecs ◆◇◇ », vert `health` et rouge `error-ink`, comme la fenêtre du jet). Le jet lui-même se fait dans la fenêtre du milieu (« On me demande »), comme avant.
- **Sur téléphone**, les réserves de mon tour tiennent sur deux lignes : la tête garde cette hauteur (56 px) dans les trois situations, sinon la carte sautait de 16 px au début de mon tour.
- Vérifié à 1512 px et 374 px, en clair et en sombre, nom court et nom de 60 caractères, sans état et avec cinq états : 146 et 162 px partout, rien ne dépasse.

**Limites connues de la main** : ouverte, elle couvre une bande du plateau au-dessus de ma carte (le jeton du joueur peut s'y trouver) ; sans le bandeau, les emplacements restants ne se lisent plus d'un coup d'œil hors du paquet (seules les cartes pâlies le disent).

**Limites connues** : sur téléphone, la ligne des emplacements d'un lanceur de niveau 17 passe sur deux lignes (17 px de plus) ; dans la fenêtre du MJ, « Interaction » passe à la ligne ; les tuiles d'action de la fenêtre portent aussi un losange (décor), à distinguer du losange plein des réserves.

## 4. Reste à faire

- **Tout est maquetté** : chaque fenêtre de la salle a sa situation dans ce document.
- **Dans la maquette**, la zone d'un sort maintenu n'est dessinée que chez le joueur : dans la salle, tout le monde la voit.

- **Après la démo** :
  - coder la refonte : la barre commune, **la carte du tour validée le 8 décembre et sa main de sorts** (« La carte du tour repensée »), la barre légère du MJ, les quatre familles de fenêtres ;
  - la main est rangée dans une nouvelle colonne générique, `characters.play_preferences`, clé `hand` : des clés de catalogue, hors verrou et hors du fil (décision d'Anthony du 8 décembre, `turn-card-handoff.md`, comme D1 à D9) ;
  - extraire la zone de chaque sort des catalogues.
- **Optimisation** :
  - pousser et ouvrir la PR du correctif 1, quand Anthony le dit ;
  - décider si la branche vide `feature/p3-fighters-window-on-opening` est abandonnée au profit de la barre commune ;
  - la liste des états écrite une fois dans la salle, possible à part.

## Simulation pas à pas du 8 décembre (avec Anthony)

Table locale « Scénario — L'antre du dragon » : Grom (guerrier Champion), Ilvara (magicienne Évocatrice), Mirelle (clerc de la Vie) et Pip (roublard Voleur), niveau 11, contre un jeune dragon rouge, deux guerriers hobgobelins et une gargouille cachée. Chaque étape est jouée dans le navigateur ; ce qui manque est noté ici.

### Points à faire relevés

- [x] **Carte du joueur hors combat** : la carte du tour, situation « Hors combat »
- [ ] **À faire** (décision d'Anthony du 9 décembre, une fois le scénario des fenêtres du combat fini) · **« Agir » hors combat du MJ** (`exploreActWindow`) : Repos, Expérience, Montrer, Donner au même endroit ; aujourd'hui dispersés (onglet « En jeu » de la fenêtre d'un personnage, menu d'un jeton, panneau « Objets »)
- [ ] **Plus tard** (décision d'Anthony du 9 décembre : d'abord le scénario des fenêtres du combat) · **Marquer un jeton hors du combat** (idée d'Anthony, à la place d'une fenêtre au lancement) : un réglage sur le jeton, que « Lancer le tour par tour » respecte
- [x] **Réactions proposées au déplacement** : un pion qui quitte la portée d'un ennemi propose l'attaque d'opportunité, au MJ comme au joueur (fait le 9 décembre, `ReactionOffers::ReachLeft` et `CreatureReachLeft`)
- [ ] **Plus tard** (décision d'Anthony du 9 décembre : d'abord le scénario des fenêtres du combat) · **Annuler depuis le fil** ce qui ne s'annule pas encore : un déplacement, un jet libre, un objet donné, un changement de tour
- [ ] **À voir plus tard** (relecture de Julien de la PR #289, décision d'Anthony du 9 décembre) · **Une créature cachée qui réagit se trahit** : `ReactionOffers::CreatureReachLeft` compte aussi les créatures cachées, et le tour du joueur se met en pause (« Le MJ décide d'une réaction… ») ; le joueur comprend qu'une créature invisible est à côté de lui. Pistes : pas de pause pour une créature cachée, ou aucune proposition tant qu'elle n'est pas révélée. **Même chose pour son attaque** (second commentaire de Julien) : la ligne « %{creature} attaque %{target}… perd X PV » (`TurnAttacks::CreatureAttackTold`) part à toute la table avec le vrai nom de la créature, même si son jeton est caché ; la nommer comme `roll_request_origin_text` (jamais une créature dont tous les jetons sont cachés)
- [ ] **Sorts sur la carte** : zone prévisualisée, sauvegardes demandées, dégâts retirés ; un sort qui dure plusieurs tours (dégâts répétés, durée décomptée), au-delà de la seule concentration
- [x] **Retirer les comportements ajoutés sans demande** (liste en attente du tri d'Anthony) : fenêtre d'action qui suit le tour, nom d'« Agir » qui change, position gardée d'une fenêtre déplacée, puces marquées d'un clic, « En attente de la réaction de… », actions du modèle recopiées dans les anciennes tables · **Tri fait par Anthony le 9 décembre : tous gardés**

#### Étape 1, narration (avant le combat)

Maquette (`renderBottom` hors combat) : le MJ n'a que son dock, « Agir », « Demander un jet », « Lancer le combat » ; le joueur n'a que sa carte, celle de son tour sans l'économie d'actions (en-tête, états, boutons des actions, « Hors combat »), sans la rangée des vignettes.

- [x] MJ : **« +2 » plus petit qu'une vignette** de combattant (à la taille d'une vignette)
- [x] MJ : **icône de dés encore sur « Demander un jet »** du dock en narration (retirée seulement du cadre des tours)
- [ ] MJ : **pas de bouton « Agir »** dans le dock hors combat · **À faire** (décision d'Anthony du 9 décembre ; il rejoint « Agir » hors combat du MJ, plus haut)
- [x] MJ : la rangée des vignettes reste en narration (la maquette n'a que le dock) : **gardée chez le MJ** (décision d'Anthony)
- [x] Joueur : **c'est l'ancienne carte** (`_story_card`), au milieu de la rangée des vignettes ; la maquette montre la carte du tour, seule
- [x] Joueur : **portrait en pointillés** (avatar vide) au lieu des **initiales**, et **barre de PV sous le portrait** en trop (les PV sont déjà dans les valeurs)
- [x] Joueur : boutons en icônes seules (fiche, inventaire, sorts, dés) au lieu des boutons de la carte du tour : le rail de la carte du tour, avec ce que la carte ouvrait déjà (décision d'Anthony : aucun comportement nouveau)
- [x] Joueur : petits boutons d'icône **pleins et colorés**, « comme un jeu vidéo », aux couleurs adoucies
- [x] **Panneaux « Dés » et « Règles » déplaçables** par leur titre, comme les petites fenêtres du tour
- [x] **Plus d'icône de dés** sur « Lancer » du panneau « Dés » (ni sur les autres « Lancer… » de la salle)

#### Étape 2, lancement et initiative

- [x] Joueur : **la fenêtre d'initiative est la belle fenêtre des jets**, avec les dés du site qui roulent ; le joueur voit son dé et son total (décision d'Anthony), même hauteur avant et après le jet

Maquette : MJ « Initiative » dans « On me demande », vue MJ ; application : table 234 en préparation.

- [x] Gardé tel quel (décision d'Anthony : « c'est ok comme ça ») : MJ : **la fenêtre qui suit les jets** est le grand panneau « Initiative des joueurs » (sablier et « En attente » sur chaque ligne, « Lancer pour eux » sur toute la largeur) ; la maquette a la petite fenêtre de 320 px dans notre DA (titre et losange, lignes serrées, « attend » en italique, pied « 1 en attente » et un petit « Lancer pour eux »), déplaçable
- [x] Gardé tel quel (décision d'Anthony : « c'est ok comme ça ») : MJ : **le dock devient « Préparation · 3 joueurs en attente », « Prêt » et « Annuler »** ; la maquette garde les trois boutons (Agir, Demander un jet, Tour suivant) et passe en combat dès « Demander l'initiative », sans étape de préparation
- [x] Gardé tel quel (décision d'Anthony : « c'est ok comme ça ») : MJ : **qui est attendu ne se voit ni sur son portrait ni sur son jeton** (portraits des joueurs estompés ou rangés derrière « +3 ») ; la maquette : pointillés dorés qui respirent et « attend » au-dessus du portrait, bulle « attend » sur le jeton
- [x] Gardé tel quel (décision d'Anthony : « c'est ok comme ça ») : MJ : **les pastilles des jets** (21, 20, 11, 5) sous les portraits pendant la préparation ; la maquette n'en montre pas, la valeur est dans la fenêtre
- [x] Joueur : **la fenêtre est modale, au milieu, la salle voilée** (la réaction est faite le 9 décembre : petite carte dorée, pas modale, **au milieu de l'écran** sur la demande d'Anthony, et non au-dessus de la carte comme la maquette ; restent le jet demandé et l'initiative ; pendant la carte dorée du MJ, le tour du joueur est en pause, ses gestes refusés avec une bulle) ; la maquette prévoit une petite carte dorée de 288 px au-dessus de la carte du joueur, le plateau visible, déplaçable (seuls les jets contre la mort restent au milieu) · **Gardé tel quel** (décision d'Anthony du 9 décembre)

#### Étape 3, le premier tour

Table 234, tour 1 (MJ) ; captures du joueur à son tour et quand une créature joue (Mirelle), contre la maquette à 1440 × 900.

- [x] Joueur : **« Réaction disponible » et « Réagir » toujours là quand un autre joue** (fait le 9 décembre : « Réagir » retiré, la fenêtre s'ouvre sur un déclencheur), même sans rien qui la déclenche (question d'Anthony : « pourquoi ça propose à Grom une réaction ? »). La maquette fait pareil ; l'application ne sait pas encore voir un déclencheur (un ennemi qui quitte sa portée : « Réactions proposées au déplacement »)
- [x] Joueur : **les boutons du tour sont un rail de mots** (Attaquer, Sorts, Actions, Objets) et « Finir mon tour » en secondaire ; la maquette : des tuiles icône et nom (avec « Ma fiche ») et « Finir mon tour » en plaque foncée. Hors combat, la carte a pris de petits boutons d'icône colorés (choix d'Anthony) : les deux cartes ne se ressemblent plus · **Gardé tel quel** (décision d'Anthony du 9 décembre)
- [x] Plateau : **pas d'anneau doré sur le jeton de celui qui joue** (la maquette l'entoure), et pas de « joue » au-dessus de son portrait (un trait dessous à la place) · **Gardé tel quel** (décision d'Anthony du 9 décembre)
- [x] Joueur : **pas de bandeau « À vous, Pip »** sur le plateau au début de son tour (à vérifier : il peut n'apparaître qu'au changement de tour) · **Gardé tel quel** (décision d'Anthony du 9 décembre)
- [x] MJ : le cadre en forme de carte de joueur (« Tour 1 », « Fin du tour par tour », « Tour suivant ») est la décision d'Anthony du 8 décembre ; « Demander un jet » en bouton plein coloré avec son nom, sans anneau doré ; « Faire réagir » remplacé le 9 décembre par la carte dorée de réaction du MJ
- [x] Joueur : la pastille « Tour 1 · Guerrier hobgobelin joue » retirée (« le joueur n'a pas besoin de savoir les tours »)
- [x] MJ : **la fenêtre d'action est la carte du joueur**, mêmes morceaux (tête, états, rail) ; « Attaquer » ouvre la fenêtre de toutes ses attaques (le cas le plus fourni, un dragon, ne tenait pas en cases)
- [x] MJ : **« Jouer ennemi » retiré** : la carte de la créature qui joue s'ouvre seule ; fermée, son portrait dans l'ordre la rouvre
- [x] Joueur : **« Réagir » seulement sur un vrai déclencheur** (fait le 9 décembre, `ReactionTriggers`) (décision d'Anthony du 9 décembre, « vrais déclencheurs seuls ») : un ennemi qui quitte son allonge, un coup reçu (déjà fait, Bouclier), des dégâts subis, un sort lancé à portée, une chute ; chantier à part

#### Étape 4, les fenêtres pendant le combat (9 décembre, en direct sur la table 234)

Tours 2 et 3 : Grom (joueur) et les créatures (MJ), chaque fenêtre ouverte et utilisée.

- [x] **Attaque d'opportunité** : carte dorée du MJ, tour de Grom en pause, attaque au corps à corps seule, ligne sans dés pour la table (« … : raté »)
- [x] **Attaque d'une créature à son tour** : arme hors de portée grisée « Hors de portée » et la suivante choisie (corrigé : l'Épée longue restait choisie), ligne sans dés pour la table
- [x] **Attaquer du joueur** : cible cliquée sur le plateau, toucher puis dégâts, fenêtre fermée après les dégâts ; l'Attaque supplémentaire laisse « Attaquer » allumé (3 attaques à niveau 11)
- [x] **Jet demandé par le MJ** : la belle fenêtre des jets au milieu, total écrit dans le chat
- [x] **« Objets » grisé quand il n'y a rien à faire** (demande d'Anthony) : ni objet dont l'action reste, ni arme à prendre ou ranger (`ItemUsesHelper#item_uses_greyed_reason`, « Rien à utiliser dans le sac. »)
- [x] **Les fenêtres du tour se ferment à la fin du tour** (« Attaquer », « Actions », « Objets ») : « Objets » restait ouverte, ses boutons encore cliquables, pendant le tour du hobgobelin (`frame_dialog_controller.js`, `openWhile` ; la fenêtre « Réaction » n'est pas concernée)
- [x] Joueur : **« Attaque 2 sur 3 »** dans « Attaquer », comme la fenêtre d'une créature (`TurnAttacksHelper#attack_count_text`)

#### Étape 5, le souffle du dragon (9 décembre, en direct sur la table 234, tour 5)

Grom tire trois fois à l'arc (trois ratés), le hobgobelin A s'approche de Mirelle et la rate, le dragon souffle (« Demander un jet », sauvegarde de Dextérité DD 17, « 16d6 feu ») : 54 lancés une fois, 27 retirés à chacun des quatre, qui réussissent ; le hobgobelin B tire sur Pip et le rate.

- [x] Joueur : **la cible n'est pas gardée d'une attaque à l'autre** : avec trois attaques, il faut recliquer le hobgobelin à chaque fois. Corrigé : la cible de la dernière attaque du tour revient choisie, si elle est encore à portée (`TurnAttacks::LastTarget`)
- [x] MJ : **la fenêtre d'attaque d'une créature n'a ni le mode (Avantage, Désavantage) ni le bonus** de celle du joueur. Corrigé : « Bonus… » au pied, les mêmes choix que le joueur, le jet par le même calcul (`TurnAttacks::ToHitRoll`)
- [x] MJ : **le texte d'exemple « 16d6 feu »** du champ des dégâts ressemble à une valeur déjà tapée. Corrigé : « Ex. : 16d6 feu »
- [x] MJ : **le souffle ne dépense pas l'Action du dragon** : « Demander un jet » de la carte de son tour ne touche pas à ses losanges. Corrigé : ouverte de la carte du tour d'une créature, la fenêtre a la pastille « Dépense son action », cochée, active dès qu'il y a un DD ; les dégâts demandés dépensent l'Action (`RollRequests::CreatureActionSpent`)
- [x] MJ : **le suivi du jet ne dit pas les dégâts en jeu** (« 16d6 feu, moitié sur une réussite »). Corrigé (`RollRequestTrackerHelper#roll_request_damage_text`)
- [x] Règle : **l'Esquive totale de Pip** (roublard de niveau 7, moine) n'est pas lue : sur une sauvegarde de Dextérité, réussie il ne prend rien, ratée la moitié ; il a perdu 27 PV au lieu de 0. Corrigé : réglage du modèle `dice_rolls.save_damage` (la capacité, la sauvegarde, la part sur une réussite et sur un échec), lu par `RollRequests::SaveDamageShare` ; le fil dit « Pip réussit son jet (Dérobade) : aucun dégât ». Seulement pour une table créée après `sheet_templates:load` (la table 234 garde sa copie du modèle)
- [x] MJ : **la créature qui joue est rangée derrière « +2 »** dans la rangée des vignettes : on ne voit pas qui joue. Corrigé : la place de qui joue (`data-plays`) n'est jamais rangée (`party_fit_controller.js`)
- [x] Plateau : **la trace du dernier déplacement de Grom (« 3 m ») reste** deux tours plus tard, alors qu'il n'a pas bougé depuis. Corrigé : elle part quand son tour suivant commence (`TurnByTurn#start_the_turn_of_the_current_fighter`), le plateau du MJ renvoyé (`PassesTheTurn#forgetting_the_trail`)
- [x] MJ : **au tour d'un joueur, aucune carte ne s'ouvre** pour le MJ (celle d'une créature s'ouvre seule) : gardé, décision d'Anthony du 9 décembre. Le MJ voit déjà le plateau, le fil et les PV, la carte dorée s'ouvre seule pour une réaction ; une carte de plus cacherait le plateau pendant le déplacement du joueur. Le portrait du joueur dans l'ordre ouvre sa fiche
- [x] Joueur : **Second souffle** (action bonus, 1d10 + niveau) et **Fougue** (sans action, une Action de plus) dans « Actions », avec leurs usages ; « Actions » reste allumé tant qu'une de ses actions reste ; **deux losanges devant « Action »** après une Fougue (demande d'Anthony)
- [x] MJ : **« Demander un jet »** : toute la table cochée, un clic sur un nom choisit cette personne seule (les clics suivants en ajoutent)
- [x] MJ : **le souffle du dragon** : « Demander un jet » avec « Dégâts sur un échec » (16d6 feu) et « Moitié sur une réussite » ; le serveur retire les dégâts quand tout le monde a lancé (le cône sur la carte viendra avec « Sorts lancés sur la carte »)
- [x] MJ : **les dégâts en plus d'une attaque** lancés avec les premiers (« 1d10+8 tranchants + 2d4 feu », chacun contre les défenses de son type, doublés par un critique)
- Gardé (décision du 6 décembre) : le MJ voit le trajet de Grom en pointillés jusqu'à son déplacement suivant ; pendant les tours, jusqu'au début de son tour suivant au plus tard

#### Étape 6, sorts, soins et jets contre la mort (9 décembre, en direct sur la table 234, tours 6 à 8)

Mirelle soigne le groupe (« Mot de guérison de groupe », 2d4+9 chacun) et frappe le hobgobelin A ; Ilvara lance « Boule de feu » (le MJ demande la sauvegarde) : le hobgobelin B la rate, prend 30 (11 comptés), meurt et quitte l'ordre ; le dragon attaque trois fois, puis souffle sur Ilvara seule (sauvegarde réussie, 25 PV retirés sur 51) ; le MJ la met à 0 PV pour la suite ; à son tour, elle rate son premier jet contre la mort (5).

- [x] Plateau : **un jeton déplacé par le MJ dans l'éditeur de carte de la salle garde sa trace** : les pointillés ne mènent plus au jeton (`BoardTokensEditor#move_tokens` n'efface pas `last_walk`) → **corrigé** : `move_tokens` efface `last_walk` avec la case
- [x] MJ : **la cible n'est pas gardée d'une attaque à l'autre pour une créature** (la 3e Lacération du dragon), alors qu'elle l'est pour un joueur → **corrigé** : `TurnAttacks::LastTarget` lit aussi les attaques d'une créature, `TurnAttacks::CreatureAim` choisit la cible et l'attaque d'avant
- [x] MJ : **à 800 px, la fenêtre « Attaquer » s'ouvre sur les cibles ou sur l'attaquant**, et grandit vers le haut quand « Bonus… » s'ouvre → **corrigé** : sans place à gauche, la fenêtre se pose au-dessus de la carte, du côté qui cache le moins de cibles (`frame_dialog_controller.js#placeAboveIt`)
- [x] Joueur et MJ : **avec l'Avantage, la fenêtre du dé montre deux dés sans le mot « Avantage »** (la ligne du fil le dit) → **corrigé** : « Avantage : … » sous le titre (`attack_roll_mode_line`)
- [x] Joueur : **un sort de soin lancé n'a ni dé ni résultat** : la carte se ferme, les PV montent (2d4+9, justes) et seul le fil le dit → **corrigé** : fenêtre des dés, une carte par cible (`spell_casts/_heal_window`)
- [x] Joueur : **la main des sorts cache le bas du plateau**, jetons des cibles compris → **corrigé** : le plateau remonte tant que la main est ouverte (`board:covered`, `board_zoom_controller.js#keepClearOf`), puis revient
- [x] Joueur et MJ : **« Lancer » d'une Boule de feu dépense seulement l'emplacement** : le MJ demande la sauvegarde à part (prévu : « Sorts lancés sur la carte ») → **corrigé en partie** : « Demander un jet » du MJ, au tour du joueur qui vient de lancer un sort, s'ouvre sur son DD des sorts, personne de coché (`RollRequests::SpellJustCast`) ; la sauvegarde automatique reste dans « Sorts lancés sur la carte »
- [x] MJ : **« Demander un jet » au tour d'un joueur coche ce joueur**, même pour la sauvegarde contre son propre sort de zone → **corrigé** : après son sort, personne n'est coché
- [x] MJ : **deux « Guerrier hobgobelin » dans « À qui »** de « Demander un jet », sans le A et le 2 du plateau → **corrigé** : nom numéroté du jeton (« Guerrier hobgobelin 2 »), dans « À qui » et le suivi des réponses
- [x] Joueur : **la fenêtre d'une sauvegarde demandée ne dit pas ce qui est en jeu** (« 16d6 feu, moitié sur une réussite »), ni qui la provoque → **corrigé** : l'enjeu et « Provoqué par … » sous le titre (`roll_requests.origin_character_id`, `RollRequests::Origin`)
- [x] Joueur : **à 0 PV, son tour ne se voit pas** : sa carte n'a ni « Finir mon tour » ni « C'est votre tour », seulement la fenêtre des jets contre la mort, et le MJ passe le tour → **corrigé** : contour doré, « Votre tour », « Lancer le jet » puis « Finir mon tour » sur sa carte
- [x] Règle : **« Lancer le jet » contre la mort reste proposé après le jet du tour** : le serveur accepte plusieurs jets dans le même tour (`CharacterVitalsController#death_save` ne vérifie que `dying?`) → **corrigé** : un jet par tour, à son tour (`CharacterSheets::DeathSaveTurn`, la manche gardée sur la ligne du fil), refusé sinon avec une bulle
- [x] MJ : **retirer beaucoup de PV d'un coup** (29 ici) demande 29 clics sur − : pas de champ où taper les dégâts → **corrigé** : champ « PV » avec « Dégâts » et « Soins » sous les PV, chez le MJ (`TypedHitPoints`)
- [x] MJ : **0 PV** : état « Inconscient », vitesse à 0, « À terre · inconscient » et le crâne sur la vignette et le jeton, fenêtre des jets contre la mort chez le joueur ; l'échec compté (1 sur 3), écrit au fil
- [x] MJ : **la sauvegarde ratée tue une créature** : le hobgobelin B quitte l'ordre ; le souffle dépense l'Action du dragon (« Dépense son action »)

