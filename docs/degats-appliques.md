# Des dégâts appliqués selon les défenses de la cible

Document de conception, préparé le 5 décembre 2026 avec Anthony. **Pas encore commencé** : rien n'est codé. Le chantier aura sa propre branche, partie de `main` **après** la refonte « une créature = une fiche » (`docs/fiches-creatures.md`, voir Décisions).

## La question d'Anthony

« Quand j'attaque avec un ennemi, comment sais-tu quels dés et quel type de dégâts appliquer ? Est-il possible d'appliquer ces dégâts directement aux joueurs ou aux ennemis ciblés, en tenant compte de leurs résistances et de leurs immunités ? Le catalogue permet-il ce branchement, ou faut-il récupérer ses valeurs ? »

## Ce qui existe aujourd'hui (5 décembre)

### L'attaque d'une créature (fiche rapide du MJ)

- Une attaque est une ligne du champ `attacks` (`FieldTypes::Attacks`) : `name`, `to_hit`, `damage` **en texte libre** (« 2d6+5 contondants »), sa portée.
- « Toucher » (`DiceRolls::CreatureAttackRecorder`) : le d20 et `to_hit`, comparés à la CA de la cible choisie avant (`TurnAttacks::CreatureTargets`), avec le désavantage à longue portée.
- « Dégâts » : `CreatureDamage.parse` lit les dés **au début du texte** et le serveur les lance ; le reste du texte (« contondants ») est recopié **tel quel** dans le fil (`damage_kind`), sans être compris.
- **Les PV ne sont jamais retirés** : le MJ lit le total dans le fil et retire les PV à la main (le − de la fiche rapide).

### L'attaque d'un joueur (tiroir « Attaquer »)

- `TurnAttacks::WeaponAttack` lance pour toucher, compare à la CA, lance les dégâts (deux fois les dés sur un coup critique) et **retire déjà les PV de la cible** (`take_hit_points`, décision du 4 décembre), annulable depuis le fil (`FeedUndos::WeaponAttack`).
- Ses dégâts sont lus de la même façon, dans le texte de la ligne d'arme (`CreatureDamage.parse(line["damage"])`), alors que le catalogue des objets a déjà les dés et le type à part (`damage_dice`, `damage_type` : « 1d8 », « tranchants »).
- Aucune défense n'est regardée : un squelette prend autant de dégâts d'une masse que d'une épée.

### Ce que dit le catalogue

- **Bestiaire** (`db/seeds/catalogs/heroic_fantasy_monsters.*.json`) : un champ `defenses` en **texte**, rempli pour 168 créatures sur 330, à la forme régulière :
  `Résistances : froid, foudre ; Immunités : feu, poison, charmé, effrayé, empoisonné`
  (147 « Immunités », 70 « Résistances », 15 « Vulnérabilités »).
  Deux pièges : les mots ne sont pas ceux des attaques (« contondant » ici, « contondants » ou « de feu » dans les dégâts), et les immunités aux **états** (« charmé ») sont mêlées à celles aux **dégâts**.
- **Dégâts des attaques du bestiaire** : toujours **un seul type** par attaque (aucun « plus 2d6 de feu » dans le catalogue fourni) : perforants (159), tranchants (127), contondants (71), puis nécrotiques, de force, de feu…
- **Personnages des joueurs** : **aucun champ** de résistance ; celle d'une espèce (le tieffelin et le feu) n'existe que dans le texte de sa capacité.
- **Le modèle** déclare déjà une liste comparable : les **états** (`character_fields.conditions`, une clé et un libellé chacun). Les types de dégâts suivraient le même chemin.

**Réponse courte** : le catalogue ne se branche pas tel quel ; il faut **récupérer ses valeurs une fois** et les ranger en clés.

## Le principe

**Le modèle nomme les types de dégâts ; les attaques et les défenses ne parlent qu'en clés.** Le serveur compare des clés, jamais des mots : aucun texte de D&D dans le code (règle « une licence est un JSON » du CLAUDE.md).

## Ce qu'il faudrait (à valider)

### 1. Les types de dégâts, déclarés par le modèle

- `character_fields.damage_types` : `[{ "key": "fire", "label": "Feu" }, { "key": "bludgeoning", "label": "Contondant" }, …]`, comme `conditions`. Vérifié par le validateur (`SheetTemplates::…Check`).
- Et les **règles** de la défense, déclarées aussi par le modèle (pas de « divisé par deux » écrit dans le code) : `damage_defenses: { "resistance": { "factor": 0.5, "round": "down" }, "immunity": { "factor": 0 }, "vulnerability": { "factor": 2 } }`, avec leur libellé.
- « Horreur cosmique » et « Plateau libre » n'en déclarent pas : les dégâts restent appliqués tels quels.

### 2. Des attaques structurées

- Le **type de champ `dice`** prévu dans « Plus tard » du CLAUDE.md (notation vérifiée : `1d8`, `2d6+2`).
- Une ligne d'attaque de créature gagne `damage_dice` et `damage_type` (une clé), comme les armes du catalogue ; le texte `damage` reste pour l'affichage. Une attaque sans `damage_dice` garde le comportement d'aujourd'hui (texte lu par `CreatureDamage`).
- Les attaques d'arme des joueurs (`CharacterSheets::WeaponAttacks`) lisent `damage_dice` et `damage_type` de l'objet au lieu du texte.

### 3. Les défenses en clés

- Un nouveau type de champ, **`damage_defenses`** (une classe du registre `FieldTypes`) : trois listes de clés (`resistances`, `immunities`, `vulnerabilities`), choisies dans `damage_types`. Sur la fiche des PNJ et ennemis, et sur celle des joueurs.
- Les immunités aux **états** restent à part (elles pourraient plus tard empêcher d'ajouter l'état, hors de ce chantier).
- Pour les joueurs : un **effet d'option** (`ChoiceEffects`, une classe du registre) `grants_damage_defense`, posé sur l'espèce ou la capacité qui la donne (tieffelin : résistance au feu). À vérifier en commençant : la liste des sources du SRD 5.2.1.

### 4. La conversion du bestiaire, faite une fois

- Une tâche (rake ou script relu, jamais une migration de `main` modifiée) lit chaque `defenses` du catalogue : découpe par « ; », reconnaît « Résistances / Immunités / Vulnérabilités », fait correspondre chaque mot à une clé (une table de correspondance fr et en, singulier et pluriel), sépare les états.
- Même chose pour le type des dégâts des attaques (« 2d6+5 contondants » → `2d6+5`, `bludgeoning`).
- **Les mots non reconnus sont listés**, jamais devinés : corrigés à la main dans le JSON.
- Le résultat est écrit **dans les fichiers du catalogue** (`db/seeds/catalogs`), relu, commité ; puis `bin/rails sheet_templates:load` (à faire valider, en local puis sur Heroku). Les tables existantes gardent leur copie (`template_snapshot`) : seules les nouvelles fiches importées du bestiaire ont les clés. Les créatures déjà copiées dans les tables sont converties aussi (décision 3, une tâche à part).

### 5. L'application des dégâts

- Un service commun, **`DamageApplication`** (un service, une méthode `call`) : des dégâts, leur type, une cible → les PV retirés selon ses défenses et les règles du modèle. Utilisé par l'attaque d'un joueur (`TurnAttacks::WeaponAttack#take_hit_points`) et par celle d'une créature.
- **L'attaque d'une créature** : après « Dégâts » sur une cible touchée, les PV sont retirés **tout seuls**, comme pour l'attaque d'un joueur, annulables depuis le fil (décision 1).
- **Le fil le dit** : « Gobelin A inflige 7 dégâts tranchants à Grom (résistance : 3) ». Annuler rend les PV vraiment retirés (déjà gardés dans la ligne, `hit_points_taken`).
- **La cible** : ses défenses sont lues sur sa fiche en jeu (`sheet_in_play`). Avec la refonte « une créature = une fiche » (`docs/fiches-creatures.md`), elles seront sur sa propre fiche.

## Ordre de travail proposé

0. La refonte « une créature = une fiche » fusionnée (décision 2).
1. `damage_types` et `damage_defenses` dans le modèle fantasy, leur vérification (validateur), le type de champ `damage_defenses`, sans rien appliquer.
2. La conversion du bestiaire et du type des armes, avec la liste des mots non reconnus, puis celle des fiches de créatures des tables existantes (décision 3).
3. `DamageApplication`, branché sur l'attaque d'un joueur (le cas qui retire déjà les PV).
4. L'attaque d'une créature, qui retire les PV toute seule (décision 1).
5. Les résistances des joueurs par leurs espèces et capacités (`ChoiceEffects`).

## Décisions d'Anthony (5 décembre)

1. **L'attaque d'une créature retire les PV toute seule**, comme celle d'un joueur : « de toute façon, le MJ peut modifier les PV des joueurs et des monstres à volonté » (et annuler depuis le fil).
2. **Après la refonte « une créature = une fiche »** (conseil suivi) : les défenses n'existent alors qu'à un endroit, la fiche de la créature ; avant, il faudrait les lire et les convertir aussi sur la copie de chaque jeton (`board_tokens.sheet`), puis les migrer une seconde fois.
3. **Tout convertir** : le catalogue fourni, et les créatures déjà copiées dans les tables (leurs fiches, après la refonte). Une tâche à part, vérifiée d'abord sur une copie de la base locale, comme la migration de la refonte ; la commande sur Heroku est à faire valider.
4. **Les résistances des joueurs dans ce chantier** (espèces et capacités, `ChoiceEffects`), pas plus tard : l'étape 5 de l'ordre de travail en fait partie.

## Pour finir le chantier

Tests (validateur, conversion du catalogue et liste des mots non reconnus, `DamageApplication` pour chaque défense, attaque d'un joueur et d'une créature, annulation depuis le fil), `docs/salle-de-jeu.md` mis à jour, une entrée à la fin de `docs/historique.md`, captures en clair et en sombre, ordinateur et téléphone.
