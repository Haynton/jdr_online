# Fiche de passage : la carte du tour et la main de sorts

Essai de la méthode du 8 décembre (demande d'Anthony : « quand tu intègres une maquette, tu as du mal à en respecter le design »). Elle sert à coder la carte du tour validée (`turn-bottom.md`, « La carte du tour repensée ») **après la démo du 11 décembre**. Rien n'est codé.

## 1. La méthode

1. **Des étiquettes communes.** Chaque morceau porte le même nom dans la maquette et dans l'application : `data-spec="turn-card.verb-rail"`. Le nom ne dépend pas des classes, qui changent d'un côté à l'autre. Liste au point 3.
2. **Un relevé chiffré des deux côtés.** `docs/prototypes/spec_measure.js`, collé dans la console (ou lancé par l'outil du navigateur), relève pour chaque étiquette :
   - la taille et la position par rapport à la carte ;
   - la police, la taille, la graisse et l'interligne du texte ;
   - les marges, l'écart entre éléments, les coins, le bord, l'ombre et l'opacité.

   **Les couleurs sont lues sous leur nom du site** (`ink`, `primary-soft`, `ink/72` pour 72 % d'encre). Le clair et le sombre donnent donc les mêmes noms, et une couleur brute qui n'est pas une couleur nommée saute aux yeux.
3. **La comparaison.** `specCompare(maquette, application)` liste chaque écart au-delà d'un demi-pixel, et chaque étiquette manquante ou en trop. Elle se fait :
   - dans quatre situations : 1512 px et 375 px, en clair et en sombre ;
   - dans le même état de jeu des deux côtés.

   **Rien n'est montré tant qu'il reste un écart non expliqué.**
4. **Un morceau à la fois.** Chaque morceau est construit dans `/dev/components` avec tous ses états, comparé, puis seulement posé dans la salle.

**Ce que le premier relevé a déjà appris** : sans les noms de couleurs, le sombre donnait 70 écarts, qui venaient tous du thème. Avec eux, il ne reste que les ombres, faites d'une couleur que le site n'a pas (point 4).

## 2. Ce que la maquette dit, chiffré

Relevé du 8 décembre, maquette à 1512 px, en clair, lanceur de niveau 17, deux états, onglet Sorts ouvert. Les valeurs du téléphone (375 px) sont données quand elles changent. En sombre, rien ne change une fois les couleurs nommées.

### La carte

| Étiquette | Maquette | Composant du site à reprendre | Écart à trancher |
|---|---|---|---|
| `turn-card` | 456 × 146 (téléphone 374 × 162), **la même dans les trois situations** (mon tour, un autre joue, à terre), fond `surface`, bord 1 px `chosen-line` (ma carte pendant mon tour), coins 12 px, marges 12 × 14 px | `GameRoomHelper::ISLAND_CLASSES` (`rounded-xl border border-line bg-surface shadow-lg`), `w-128` comme `_turn_card` aujourd'hui (456 px dans la maquette) | Bord doré seulement pendant mon tour (`border-chosen-line`) ; ombre de la maquette ≠ `shadow-lg` (D3) ; largeur 456 ≠ 512 (D7) |
| `turn-card.head` | 40 px de haut (téléphone 56), écart 10 px | — | — |
| `turn-card.portrait` | carré 36 px, coins 10 px, **couleur brute** `rgb(91,74,44)` et blanc, initiales 13 px en 800 | `characters/_avatar` (image) ou les initiales et la couleur de camp (`combat_portrait_classes`, `character_side_classes`) | Forme et couleur (D4) |
| `turn-card.sheet-badge` | rond 20 px, `surface`, bord `line`, masque 12 px, à −6 px du coin bas gauche | icône `shared/icons/_venetian_mask` | nouveau petit partiel |
| `turn-card.name` | 15 px en 700, interligne 20, `ink`, une ligne coupée par « … », nom entier en info-bulle | `truncate` | — |
| `turn-card.reserves` | une ligne, 11,5 px en 600, écart 2 × 10 px ; losange plein et mot (`ink`) ; dépensé : losange vide, 500, `muted` ; pas (« 6 m ») avec l'icône `footprints` | le losange du site (`shared/_steps_band` le dessine déjà) | Tailles hors échelle (D2) |
| `turn-card.stat-value` / `hit-points` | 17 px en 800, `ink` / `health` (rouge `error-ink` à la moitié, `hit_points_bar_color`) | `game_rooms/_stat_value` | taille (D2) |
| `turn-card.stat-label` | 9 px, capitales, espacement 0,45 px, `muted` | `game_rooms/_stat_box` | taille (D2) |
| `turn-card.states` | une ligne réservée de 22 px, écart 4 px ; vide : « Aucun état » 11 px `muted` | — | — |
| `turn-card.state` | 22 px, coins 6 px, `field`, 11 px en 600 `ink`, détail en 500 `ink/72`, marges 7 px | aujourd'hui `FighterConditionsHelper::CHIP_CLASSES` (pilule 28 px dorée avec un trait) | La maquette change la forme : nouveau style, ou nouvelle variante de la pastille (D5) |
| `turn-card.state-held`, `state-concentration` | même forme, `primary-soft`, texte `primary-soft-ink`, croix de 16 px, marge droite 3 px ; la concentration cède sa place la première | — | idem (D5) |
| `turn-card.states-more` | « +N », même forme, fond `field`, texte `ink` (la maquette voulait `link`, une règle plus forte l'en empêche : relevé), ouvre Ma fiche | — | `link` ou `ink` |
| `turn-card.verb-rail` | 40 px, fond `field`, trait intérieur `field-line/25`, coins 8 px, marge 3 px, écart 4 px | le sélecteur de thème (`shared/_theme_selector` : même rail) | Nouveau composant partagé : le rail du thème en version boutons (D1) |
| `turn-card.verb` | 34 px, coins 6 px, 12,5 px en 600, marges 10 px ; téléphone : 40 × 34, icône 16 px seule | — | taille du texte (D2) |
| `turn-card.verb-chosen` | `primary-soft`, `primary-soft-ink`, 700, trait intérieur `chosen-line`, petite ombre | proche de `button_classes(:attention)` | ombre (D3) |
| `turn-card.verb-spent` | opacité 0,45, `disabled` | `disabled:opacity-50` des boutons du site | 0,45 → 0,50 (D6) |
| `turn-card.end-turn` | 118 × 40, coins 8 px, bord `line`, fond `surface`, 12 px en 600, marges 12 / 8 px, chevron 14 px | `button_classes(:secondary, size: :compact)` (`h-10 px-3 text-sm`, 14 px) | Texte 12 px au lieu de 14 (D2) ; « plus rien à payer » : `button_classes(:primary)` |
| `turn-card.who-plays` | hors de mon tour : sablier 14 px `brass`, « Mirelle » `ink`, « joue » `muted`, 12,5 px en 600, 40 px de haut ; « ? » pour une créature cachée | la pastille « Tour 2 · X joue » (même nom montré) | taille du texte (D2) |
| `turn-card.react` / `react-spent` | à la place de `end-turn`, même forme, bouclier 14 px ; fenêtre ouverte : `primary-soft`, `primary-soft-ink`, bord `chosen-line` ; réaction utilisée : opacité 0,50, `disabled` | `button_classes(:secondary, size: :compact)` | — |
| `turn-card.down` | à terre : la ligne des réserves, « À terre · inconscient » en `error-ink`, losange `error-ink` ; PV « 0 » en `error-ink`, portrait grisé | `hit_points_bar_color` (rouge à 0) | — |
| `turn-card.death-saves` | à terre : le pied, « Réussites » et « Échecs » 12 px `muted`, trois losanges de 11 px chacun, `health` et `error-ink` | les points des jets contre la mort de la salle (`health`, décision du 1er décembre) | — |

### La main

| Étiquette | Maquette | Composant du site à reprendre | Écart à trancher |
|---|---|---|---|
| `hand` | rangée droite au-dessus de la carte, 16 px au-dessus d'elle, 10 px entre deux cartes, 8 sorts et « Grimoire » au plus ; téléphone : rangée qui défile, « Grimoire » d'abord | — | — |
| `hand.spell-card` | 96 × 117 (41/50), coins 11 px, `surface`, bord `line`, marges 10 / 8 / 16 px | `SpellDecksHelper::DECK_CARD_CLASSES` : **identique** | ombre : `shadow-md` du site |
| `hand.spell-school` | 8 px, 700, capitales, espacement 0,06 em, couleur de l'école (`card-tone-N`) | `game_rooms/_spell_deck_card_face` | Espacement 0,12 em sur le site (coupe « ENCHANTEMENT ») : reprendre 0,06 em |
| `hand.spell-name` / `spell-cost` | 10 px en 800 `ink` / 9,5 px en 600 `link` | idem | — |
| `hand.spell-card-refused` | opacité 0,55, la raison au pied | — | 0,55 → 0,50 (D6) |
| `hand.pile-card` | « Grimoire », l'icône grimoire du site, « 17 préparés » | l'icône de « Sorts » (`GameRoomHelper::PANEL_ICONS`) | tranché : le mot et l'icône du site |

## 3. Le temps réel et la légèreté (règles de `CLAUDE.md` et de l'optimisation)

La carte et la main obéissent aux règles de la salle (« La salle de jeu ne se recharge jamais ») et à la conception retenue pour la refonte (`turn-bottom.md`, « La conception retenue ») :

| Morceau | Qui l'envoie, à qui | Comment |
|---|---|---|
| La barre d'ordre (portraits, « Tour 2 · X joue ») | **une seule barre pour tous**, une fois sur le flux de la table (refonte de `TurnByTurns::StripSender`) | remplacée d'un bloc (son contrôleur recalcule tout) ; rattrapage par `RoomResync` |
| Ma carte du tour | **à moi seul, seulement quand elle change** : au « Tour suivant », deux cartes au plus (celle qui finit, celle qui commence) | **morphing** (`attributes: { method: :morph }`) : le verbe choisi et la position de défilement restent |
| Ce qui reste du tour (losanges, mètres) | `TurnByTurns::TurnActionsSender`, `MovementSender` | morphing de la ligne seule |
| Mes états | l'envoyeur des valeurs du personnage (`SharesCharacterChanges`) | morphing ; **la ligne est toujours là** (réservée), rien ne bouge |
| PV, CA | `SharesCharacterChanges#share_the_new_values` | morphing |
| La main de sorts (cartes visibles) | rendue avec ma carte | légère : 8 cartes au plus |
| « Grimoire » (la liste) et la grande carte | **chargés à leur ouverture** (Turbo Frame `loading: :lazy`, comme `game_rooms/_spell_deck_on_opening`) | jamais envoyés en direct ; un cadre chargé à l'ouverture garde une boîte (jamais `contents`) |
| La fenêtre d'un sort | par la requête de son ouverture | — |

**À respecter dans le HTML** :
- **Ce qui n'existe qu'avec JavaScript** (le survol qui agrandit une carte, l'épinglage) se montre par `hidden scripted:flex`, jamais par `hidden` retiré dans `connect`. Le HTML envoyé par le serveur est juste tel quel, puisque le morphing le remet tel que le serveur l'écrit.
- **Le choix du verbe** (`aria-pressed`) est écrit par le serveur, pas seulement par le contrôleur, sinon un morphing le perd. **Point à vérifier en codant.**
- **Ce qui se lit dans un champ** (une place de la salle, `GameRoomPlaces`), jamais une clé du jeu écrite en dur. Exemples : les losanges du tour (Action, Bonus…), la CA (`defense_field`), les états.
- **La boîte du bas** (`#bottom` dans la maquette) laisse passer le pointeur. Seules la carte et la main le prennent (`pointer-events-none` sur la boîte, `pointer-events-auto` sur elles). Sans ça, elle couvrait le pied des fenêtres.

## 4. Décisions d'Anthony (8 décembre)

- **D1. Le rail des verbes : accepté.** Un nouveau partiel partagé, `shared/_segmented_buttons`, frère du sélecteur de thème : même rail, des boutons au lieu de choix, dans `/dev/components`.
- **D2. Les tailles de texte : arrondies à l'échelle de Tailwind**, sauf quand l'arrondi casse le design. Dans ce cas seulement, la taille exacte (`text-[11.5px]`), écrite une fois dans une constante. À mesurer morceau par morceau avec le relevé : un nom qui passe sur deux lignes ou une ligne qui déborde, c'est l'arrondi qui casse.
- **D3. Les ombres : celles du site.** `shadow-lg` pour la carte, comme les îlots ; `shadow-md` pour les cartes de sort. Le relevé les dira différentes de la maquette : écart expliqué.
- **D4. Le portrait : accepté.** L'avatar du site (`characters/_avatar`), ou les initiales sur la couleur du camp, en carré de 36 px aux coins de 10 px.
- **D5. Les étiquettes d'état : accepté.** Une variante « sur la carte du joueur » à côté de `FighterConditionsHelper::CHIP_CLASSES` ; la pastille du MJ reste.
- **D6. Les opacités : 0,50**, celle du site pour un bouton désactivé.
- **D7. La largeur : celle de la maquette, 456 px.** La carte de la salle passe de `w-128` à 456 px.
- **D8. Les étiquettes `data-spec` dans l'application : accepté.** Elles passent par un helper (`spec_tag("turn-card.name")`) qui ne les écrit qu'en développement et en test.
- **D9. La carte de la pile : le mot « Grimoire » et l'icône grimoire du site.** Fait dans la maquette.
- **Où garder la main : décidé.** Une colonne JSON générique sur le personnage, `characters.play_preferences`, clé `hand`. Ce qui y est rangé :
  - **le contenu** : la liste des clés de catalogue des sorts épinglés, jamais leurs noms ;
  - **ce qui n'y va pas** : rien sous le verrou, rien dans le fil, rien que le MJ annule ; un sort qui n'est plus préparé quitte la main au prochain affichage.

  Écartés :
  - **`play_state`** : il garde l'état de jeu, écrit sous verrou et annulable depuis le fil ; épingler n'est pas une action de jeu, et cette colonne n'existe pas avant l'étape 1 du rangement ;
  - **`localStorage`** : le HTML ne serait plus juste dès le serveur, et la main suivrait l'appareil au lieu du joueur.

  Générique : épingler des raccourcis vaut pour tout jeu. D'autres préférences de jeu pourront y entrer plus tard (l'onglet choisi). Migration après la démo, avec la carte.
- **Après l'essai** : si la méthode a tenu, la noter comme règle dans `CLAUDE.md`.
