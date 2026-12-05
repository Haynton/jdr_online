## Quoi
Ce que fait la PR, en une ou deux phrases.

## Pourquoi
User story concernée (ex. J11, MJ59) et palier.

## Décisions d'architecture à valider
Gem, migration, registre, nouveau dossier, configuration, temps réel, composant partagé : ce qui change, pourquoi, ce qui a été écarté. « Aucune » sinon. Anthony tranche et pose l'étiquette `architecture-ok` (voir « Qui décide de l'architecture » dans CLAUDE.md).

## Comment tester
- Étapes pour vérifier en local
- Commandes à lancer (migration, seed)

## Captures
Si l'interface change (clair et sombre).

## Checklist
- [ ] Tests et RuboCop au vert (CI)
- [ ] Textes ajoutés dans `fr.yml` et `en.yml`
- [ ] Migrations lancées et `schema.rb` inclus
- [ ] Aucun secret ni fichier `.env` dans les commits
- [ ] Permissions vérifiées côté serveur, pas seulement dans la vue
- [ ] Testé avec deux navigateurs si temps réel
