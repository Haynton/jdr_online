# Harmonie des fenêtres de la salle de jeu

Check-up du 9 décembre (branche `style/p3-window-radius-audit`), demandé par Anthony après la fusion de la PR #289 : arrondis, marges, en-têtes, croix et boutons des fenêtres de la salle. **Barème et jeu de composants validés par Anthony le 9 décembre, appliqués le 12 décembre** (les sept étapes de la section 5, voir « Fait dans `style/p3-window-radius-audit` » dans `docs/historique.md`). Ajout du 12 décembre : dans une fenêtre encadrée d'or, la croix prend la place du coin en escalier en haut à droite, à 6 px du filet ; toutes les icônes de croix à 16 px.

Mesures faites dans le code et à l'écran sur ordinateur (fenêtre de 1098 × 866 px, compte du MJ et de Grom, table 234). Le téléphone n'est mesuré que dans le code, pas encore à l'écran.

## 1. Ce qui existe aujourd'hui

### Familles de fenêtres

| Famille | Exemples | Arrondi | En-tête | Titre depuis le bord |
|---|---|---|---|---|
| Îlots | Barre d'outils, sorties, vue, chat, carte du tour, dock du MJ | 12 px | Pas d'en-tête | — |
| Panneaux | Cartes, Personnages, Objets, Rencontre, Référence, Jukebox, Dés | 12 px | 44 px | 20 px |
| Petites fenêtres du tour | Attaquer, Actions, Objets, Réaction, carte d'action du MJ | 16 px | 40 px | 12 px |
| Fenêtres simples | Ordre des combattants, États, Donner, Transférer, Bourse, Résistances, Paramètres, Confirmation, Détails, Notifications | 16 px | 52 px | 24 px |
| Fenêtres à onglets | Fiche du joueur, fenêtre d'un PNJ | 16 px | 96 px | 32 px (vignette), onglets à 24 px |
| Cartes dorées | Demande de jet, réaction, initiative, grande carte de sort, jet du fil, « Demander un jet » | 18 px | 60 px pour « Demander un jet » | 36 px pour « Demander un jet » |

Ces familles sont cohérentes. Le 16 px du haut de l'écran et les 12 px entre deux îlots empilés sont les mêmes partout.

### Écarts relevés

1. **La carte d'action du MJ et le dock ne vont pas ensemble.** La carte du « Jeune dragon rouge » a des coins de 16 px, posée sur le dock à 12 px, et les deux font la même largeur (512 px). Elle prend la forme d'une petite fenêtre du tour (`TurnWindowsHelper::WINDOW_CLASSES`) alors qu'elle joue le rôle d'une carte du tour.
2. **Les cadres intérieurs ne suivent pas les coins.** Pour que deux courbes restent parallèles, il faut : arrondi intérieur = arrondi extérieur − écart.

   | Cadre | Coins | Écart | Arrondi intérieur | Il faudrait |
   |---|---|---|---|---|
   | Cartes dorées (`inset-[7px] rounded-[13px]`) | 18 px | 7 px | 13 px | 11 px |
   | Fenêtres à onglets (`shared/_window_frame`) | 16 px | 6 px | 12 px | 10 px |
   | Halo doré de la carte du tour du joueur (`-inset-1`) | 12 px | −4 px | 13 px | 16 px |

3. **La vignette et les onglets des fenêtres à onglets ne sont pas alignés** : la vignette commence à 32 px du bord, les onglets à 24 px (`WindowTabsHelper`).
4. **Les vignettes à l'intérieur des fenêtres ont deux arrondis** : 8 px pour la plupart (lignes des panneaux, cases des fenêtres du tour), 10 px pour les vignettes des combattants, les cartes de capacité, les cartes d'attaque et le « +5 » de la barre.
5. **Les croix ont deux arrondis.** Les 27 croix passent par le même bouton (`button_classes(:quiet, size: :close)`, 32 px, arrondi 8 px). Mais deux familles le recouvrent d'un arrondi de 12 px : les petites fenêtres du tour (`TurnWindowsHelper::HEAD_CLASSES`, `[&>button]:rounded-xl`) et les fenêtres à onglets (`WindowTabsHelper::WINDOW_CLOSE_CLASSES`). Leur place change aussi : à 9 px du bord droit et 7 px du haut dans un panneau, à 12 px dans une fenêtre simple.
6. **Les en-têtes ont cinq hauteurs** : 40, 44, 52, 60 et 96 px. Le titre commence à 12, 20, 24, 32 ou 36 px du bord.
7. **Les boutons ont six hauteurs** :

   | Hauteur | Où | Selon CLAUDE.md |
   |---|---|---|
   | 44 px | Barre d'outils | Îlot à part |
   | 40 px | Règle générale | Oui |
   | 36 px | Attaquer et les autres verbes de la carte du tour (`PlayerTurnCardVerbsHelper::BUTTON_CLASSES`, `h-9`), « Demander un jet » du dock, « +5 » sur téléphone (`PHONE_OTHERS_BUTTON_CLASSES`) | **Non** |
   | 34 px | Choix segmentés (`SegmentedButtonsHelper`, `h-8.5`) | **Non** |
   | 32 px | Lignes d'une liste (`:row`), croix (`:close`) | Oui (exceptions décidées) |
   | 28 px | Cases des petites fenêtres du tour | Oui (décision du 8 décembre) |

8. **Pas de règle pour la largeur des boutons.** Un bouton seul est tantôt pleine largeur, tantôt à la taille de son texte. Dans le dock du MJ, « Demander un jet » (36 px) prend toute sa colonne, alors que « Tour suivant » (40 px), juste à côté, se limite à son texte.
9. **Sur téléphone, trois marges de côté** :
   - 8 px : carte du tour, dock, petites fenêtres du tour (`max-md:left-2 max-md:right-2`, `max-md:w-[calc(100vw-1rem)]`) ;
   - 12 px : panneaux (`inset-x-3`), outils de carte ;
   - 16 px : fenêtres simples, cartes dorées, grande carte de sort, bulles (`w-[min(…,calc(100vw-2rem))]`, `inset-x-4`).

   C'est pourquoi la carte du dragon dépasse du Jukebox (capture d'Anthony du 9 décembre).
10. **Sur téléphone, un panneau ouvert passe sous la carte du tour, mais par-dessus le dock.** La carte du dragon flotte au milieu du Jukebox, avec un dock vide dessous.

### Ce qu'on garde tel quel

- **Les marges des cartes dorées** : 22 px sur les côtés de la carte de réaction, 32 px sur la carte de demande de jet. La carte de réaction est plus étroite (288 px), et 32 px y ferait passer les boutons à la ligne.
- **La taille des cartes de sort** : arrondis de 11, 12, 14 et 18 px, de la petite carte du paquet à la grande carte ouverte. L'arrondi suit la taille de la carte, comme pour un vrai jeu de cartes.
- **« Demander un jet » à 18 px** : déjà décidé, la fenêtre est encadrée d'or comme la carte d'un jet (`RollRequestDialogFrameHelper`).

## 2. Le jeu de composants des fenêtres

Demande d'Anthony du 9 décembre, après « Demander un jet » et « Attaquer » : les fenêtres grossissent vite (beaucoup d'informations, de gros éléments), chaque fenêtre a ses propres tailles, et des boutons répartis sur toute la largeur côtoient un bouton à la taille de son texte. **Il faut une liste fermée de types de composants, compacts, et s'y tenir dans toutes les fenêtres.**

### Ce qu'on mesure aujourd'hui dans « Demander un jet »

| Élément | Hauteur | Forme | Texte |
|---|---|---|---|
| En-tête | 60 px | — | — |
| Personnes et créatures (« Toute la table », « Grom ») | 28 px | pastille | 12 px |
| Onglets (« Caractéristiques »…) | 32 px | arrondi 8 | 12 px |
| Cases (« Force »…) et mode (« Normal »…) | 32 px | arrondi 8 | 12 px |
| Pas à pas du DD et du bonus | environ 32 px (boutons de 28 px) | pastille | 13 px |
| « Sans DD » | 28 px | pastille | 12 px |
| Propositions de DD (« 16 Pip · DD des capacités ») | 24 px | pastille | 11 px |
| Champ « Dégâts sur un échec » | **40 px** | arrondi 8, fond de champ | 14 px |
| « Moitié sur une réussite » | 28 px | pastille, contour doré | 12 px |
| Boutons du pied | **40 px** | arrondi 8 | 14 px |
| Pied | 81 px | — | — |

Sept hauteurs dans une seule fenêtre, trois formes, quatre tailles de texte. Le champ et le bouton du pied, à 40 px, suivent la règle des pages, pas celle de la fenêtre.

Même constat dans « Attaquer » : le mode (Normal, Avantage, Désavantage) en cases réparties sur toute la largeur, puis « Toucher » seul, à la taille de son texte, avec un autre style.

### Principe

- **Une fenêtre a son propre jeu, plus compact que celui des pages.** Les pages (création, Paramètres, « Préparer ma campagne ») gardent leurs champs et boutons de 40 px. Dans une fenêtre ou un panneau de la salle, **tout contrôle fait 32 px**.
- **Une seule forme pour tout ce qui se choisit ou se tape : le rectangle arrondi de 8 px.** La pastille ronde est réservée aux personnes et aux créatures (une vignette ronde dedans) et aux propositions, qui ne sont que des raccourcis.
- **Deux éléments posés sur une même ligne ont la même hauteur**, quel que soit leur type (le DD et « Sans DD », les dégâts et « Moitié sur une réussite »).
- **Pas de bouton à la taille de son texte dans une fenêtre.** Les boutons d'une même rangée se partagent la largeur à parts égales ; un bouton seul prend toute la largeur. Seul un lien texte (« Bonus… ») reste à sa taille.
- **Le texte d'un bouton ne passe jamais à la ligne** (relevé par Anthony le 9 décembre sur la maquette de la carte de réaction : « Autre réaction » sur deux lignes, plus haut que « Ignorer » à côté). Une rangée de boutons ne se partage la largeur que si chaque texte tient sur une ligne ; sinon les boutons s'empilent, un par ligne, toujours sur toute la largeur. Un nom trop long pour une ligne entière (une arme) est coupé par « … », entier en info-bulle.

### Les types de composants (proposition)

| Type | Sert à | Hauteur | Forme | Texte | Exemples |
|---|---|---|---|---|---|
| **Bouton d'action** | Envoyer, valider, annuler | 32 px | arrondi 8 ; principal, secondaire, attention, danger | 13 px, 600 | « Demander », « Toucher », « Lancer » |
| **Champ** | Taper un texte ou un nombre | 32 px | arrondi 8, fond de champ | 13 px | « Dégâts sur un échec » |
| **Pas à pas** | Régler un nombre (− 15 +) | 32 px | arrondi 8, fond de champ, − et + dedans | 13 px | DD, bonus, quantité |
| **Case de choix** | Choisir parmi des options exclusives, en grille ou en rangée | 32 px | arrondi 8, contour ; choisie : doré tonal et contour doré | 13 px, 500 (600 choisie) | Force…, Normal / Avantage / Désavantage |
| **Bascule** | Un oui / non posé à côté d'un autre contrôle | 32 px | la case de choix, seule | 13 px | « Sans DD », « Moitié sur une réussite » |
| **Onglet** | Changer de partie de la fenêtre | 32 px | trait dessous | 13 px | « Caractéristiques », « Jets de sauvegarde » |
| **Pastille de personne** | Choisir des personnes ou des créatures | 28 px | pastille, vignette ronde de 20 px | 12 px | « Grom », « Jeune dragon rouge » |
| **Proposition** | Raccourci qui remplit un autre contrôle | 24 px | pastille, contour fin | 11 px | « 16 Pip · DD des capacités » |
| **Lien** | Ouvrir une option repliée | à sa taille | texte doré | 13 px, 600 | « Bonus… » |
| **Légende de section** | Nommer un groupe | — | majuscules | 11 px, 600, `muted` | « À QUI », « DÉ », « MODE » |

### Les espacements

| Où | Valeur |
|---|---|
| En-tête | 44 px, titre à 16 px du bord, croix à 6 px du bord droit et du haut |
| Bord de la fenêtre au contenu | 16 px (12 px dans une petite fenêtre du tour de 320 px) |
| Légende → son contrôle | 6 px |
| Entre deux contrôles d'un même groupe | 8 px |
| Entre deux groupes | 16 px |
| Pied | les boutons d'action, 12 px au-dessus et au-dessous, un trait au-dessus si le contenu défile |

Avec ce jeu, l'en-tête de « Demander un jet » passe de 60 à 44 px, son pied de 81 à 56 px, et chaque rangée de contrôles perd 0 à 8 px.

### Questions ouvertes sur le jeu

- ~~**32 px pour tout bouton dans une fenêtre**~~ : **validé par Anthony le 9 décembre**, avec la maquette « après » du bas de « Demander un jet » (tout à 32 px, une forme, boutons du pied à parts égales). Une variante de taille pour les fenêtres sera ajoutée à `button_classes`, et la règle des 40 px de CLAUDE.md dira cette exception.
- ~~**Texte de 13 px**~~ : validé avec la maquette « après » (13 px dans tous les contrôles d'une fenêtre).
- ~~**Pas à pas**~~ : validé avec la maquette « après » (rectangle de 8 px, comme le champ).
- ~~**Les cartes dorées**~~ : **validé par Anthony le 9 décembre, elles suivent le jeu des fenêtres.** Leur cadre doré et leurs ornements restent ; leurs boutons passent à 32 px, une arme ou un sort par ligne, « Lancer » de la demande de jet sur toute la largeur. Maquette du 9 décembre (carte de réaction à 288 px) : boutons de 32 px, une arme par ligne ; « Autre réaction » et « Ignorer » côte à côte seulement s'ils tiennent chacun sur une ligne, sinon empilés.

## 3. Barème proposé

Barème arrêté par Anthony le 9 décembre : toutes les lignes sont validées.

| Sujet | Proposition | Statut |
|---|---|---|
| Arrondi des cadres | Îlots, panneaux, carte du tour et dock : **12 px**. Toutes les fenêtres : **16 px**. Cartes dorées : **18 px** | Carte du MJ à 12 px validée |
| Cadres intérieurs | Arrondi intérieur = arrondi extérieur − écart (11, 10 et 16 px ci-dessus) | Validé |
| Arrondi dedans | Boutons, croix et vignettes : **8 px**, sans exception (les 12 px des croix et les 10 px des vignettes disparaissent) | Validé |
| Vignette et onglets | Onglets alignés sur la vignette, **à 32 px** | Validé |
| En-têtes | **44 px** pour toutes les fenêtres et tous les panneaux, petites fenêtres du tour comprises (titre à 16 px du bord). Les fenêtres à onglets et les cartes dorées gardent leur en-tête (vignette, ornements) | Validé |
| Croix | Centrée en hauteur dans l'en-tête, **à la même distance du bord droit que du haut** : 6 px dans l'en-tête de 44 px | Validé |
| Hauteur des boutons | Dans une fenêtre, un panneau ou une carte : **32 px**, comme tout contrôle, boutons à icône de la carte du tour compris. Sur une page : 40 px | Validé |
| Largeur des boutons | Dans une fenêtre : **jamais à la taille du texte**. Les boutons d'une rangée se partagent la largeur, un bouton seul la prend toute ; à côté d'un lien (« Bonus… » d'« Attaquer »), le bouton prend la place qui reste. Seul un bouton dans une ligne de liste (« Donner ») reste à sa taille, pour laisser lire le nom | Validé |
| Marges sur téléphone | **12 px** partout (panneaux, fenêtres, cartes dorées, carte du tour, dock, bulles) : la même largeur pour tout | Validé (12 px) |
| Panneau ouvert sur téléphone | Il passe **par-dessus** la carte du tour et le dock : un seul élément à la fois sur un téléphone | Validé |

## 4. Questions ouvertes

- ~~**En-têtes**~~ : **décidé par Anthony le 9 décembre, en-tête harmonisé partout** : 44 px, les petites fenêtres du tour comprises.
- ~~**Verbes de la carte du tour**~~ : **décidé par Anthony le 9 décembre, boutons à icône harmonisés** : 32 px comme les autres contrôles des fenêtres, pas d'exception.
- **Choix segmentés à 34 px** : ils deviennent des cases de choix de 32 px.
- ~~**Marges sur téléphone**~~ : **décidé par Anthony le 9 décembre, 12 px partout.**
- ~~**Bulles**~~ : **décidé par Anthony le 9 décembre, 12 px aussi** (`TOAST_STACK_CLASSES`, partout sur le site) : tout ce qui flotte sur téléphone a les mêmes bords.

## 5. Ordre de travail proposé

Une fois le barème arrêté, un commit par règle, pour que chacun se relise seul :

1. Arrondis des cadres et cadres intérieurs
2. Croix et vignettes à 8 px
3. Le jeu de composants des fenêtres : une taille de bouton pour les fenêtres, puis champ, pas à pas, case de choix, bascule, pastilles, sur `/dev/components`
4. « Demander un jet » et « Attaquer » passés au jeu, comme premier essai à valider
5. Les autres fenêtres et panneaux, un commit par famille
6. En-têtes et place des croix
7. Téléphone : marges et superposition

Puis captures en clair et en sombre, sur ordinateur et sur téléphone, et la règle retenue écrite dans CLAUDE.md (section Composants).
