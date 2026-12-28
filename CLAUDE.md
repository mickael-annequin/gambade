# Gambade 🐶

## Le projet
Application « compagnon de balade » pour mon chien. Pendant une balade, l'app enregistre :
- le trajet GPS (affiché sur une carte),
- la distance (km) et la durée,
- le nombre de chiens rencontrés,
- (les photos de balade ont été retirées : seule la photo du chien reste, sur sa fiche.)
Elle garde aussi un historique et des statistiques des balades.

- **Utilisateur** : moi seul, avec un seul compte (pas d'inscription publique : le compte est créé par `db/seeds.rb`).
- **Objectifs** : d'abord un outil personnel que j'utilise tous les jours ; ensuite un projet portfolio.
- **Interface** : en français. **Code** (variables, classes, commits) : en anglais.
- **Support** : site web pensé d'abord pour le mobile (téléphone Android), installable en PWA.
- **Budget** : gratuit (offres gratuites des services). Passer à un service payant seulement si c'est vraiment nécessaire, et après en avoir discuté.

## Versions prévues
État détaillé et cases à cocher : [docs/roadmap.md](docs/roadmap.md).

- **MVP et V1 — PWA (Rails 8)** : ✅ faits, sauf la **carte de chaleur** (*heatmap*) sur la carte globale, prévue vers 20–30 balades GPS. En ligne sur https://gambade.onrender.com, installable en PWA. Le suivi GPS utilise l'API de géolocalisation du navigateur, qui ne suit la position que si la page reste ouverte. Pour compenser :
  - l'écran reste allumé pendant la balade (API *Screen Wake Lock*) ;
  - les points GPS sont sauvegardés au fur et à mesure dans le téléphone, pour ne rien perdre si la page se ferme et pouvoir reprendre la balade ;
  - les points GPS trop imprécis sont ignorés ;
  - une balade peut être saisie ou corrigée à la main (et sa fin coupée).
- **V1+** : suivi santé et suivi du poids faits ; objectifs/badges et lieux favoris pas commencés.
- **V2 — App Android avec Capacitor** : la coquille Android existe dans `mobile/` et charge le site en ligne. But : le **GPS en arrière-plan** (téléphone en poche, écran éteint) grâce au plugin `@capacitor-community/background-geolocation`, en JavaScript, sans Swift ni Kotlin (choisi plutôt que Hotwire Native pour ça). Le contrôleur Stimulus `tracking_controller.js` choisit déjà la source de position (plugin dans l'app Android, sinon navigateur). **Reste à tester en vraie balade.** Build depuis une copie Windows (`mobile/sync-android.sh`, puis Android Studio), gratuitement.
- Toute la logique de suivi GPS reste isolée dans `tracking_controller.js` : c'est le seul endroit qui dépend de la source de position.

## Priorités
1. **La rapidité**, surtout la liste des balades.
2. **Les mises à jour de sécurité** (gems, packages, alertes Dependabot).
3. **Les petites améliorations.**

## Stack technique
| Besoin | Choix | Pourquoi |
|---|---|---|
| Framework | Ruby on Rails 8 | Enseigné au Wagon, PWA intégrée |
| Base de données | PostgreSQL | Enseigné au Wagon |
| Front | HTML/ERB, CSS (SCSS), Bootstrap | Enseigné au Wagon |
| JavaScript | Stimulus (+ Turbo) | Standard Rails / Wagon |
| Connexion | Devise | Enseigné au Wagon |
| Carte | Mapbox GL JS (offre gratuite) | Enseigné au Wagon |
| Photo du chien | Active Storage + Cloudinary (offre gratuite) | Enseigné au Wagon |
| App mobile (V2) | Capacitor + Android Studio | GPS en arrière-plan en JS |
| Hébergement | Render (appli) + Neon (base PostgreSQL), offres gratuites | Heroku n'a plus d'offre gratuite |

Environnement de dev : Windows + VS Code (extension WSL), avec **WSL2 « Ubuntu » (Ubuntu 26.04)** (utilisateur `mika`). Installé : Ruby 3.4.13 (rbenv), Rails 8.1.4.1, PostgreSQL 18, Node 24 (nvm ; 22 minimum pour Capacitor), foreman (pour `bin/dev`). libvips n'est pas installé : l'appli démarre sans (la photo du chien est traitée par Cloudinary). Projet dans `~/code/mickael-annequin/gambade`. Les commandes Rails se lancent dans le terminal Ubuntu.

## Structure des dossiers (Rails standard)
```
gambade/
├── app/
│   ├── models/                  # Les données (balades, points GPS, chien…)
│   ├── controllers/             # La logique des pages
│   ├── views/                   # Les pages HTML (ERB)
│   │   └── pwa/                 # Manifest et service worker de la PWA
│   ├── javascript/controllers/  # Contrôleurs Stimulus (suivi GPS, carte…)
│   └── assets/stylesheets/      # Le CSS
├── config/
│   ├── routes.rb                # Les URLs de l'app
│   └── credentials.yml.enc      # Secrets chiffrés de Rails
├── db/
│   ├── migrate/                 # Historique des modifications de la base
│   └── schema.rb                # Référence : état actuel de la base
├── docs/                        # Roadmap et notes du projet
├── test/                        # Les tests
└── mobile/                      # Coquille Android Capacitor (V2)
```
- **Ne jamais mettre de clé API en dur dans le code** : passer par des variables d'environnement (`.env` ignoré par Git en local, variables d'environnement de Render en production, ex. `MAPBOX_API_KEY`, `CLOUDINARY_URL`) ou par `config/credentials.yml.enc`.
- Pour connaître la structure de la base, se référer à `db/schema.rb` (généré automatiquement, ne pas le modifier à la main).

## Conventions de code
- Conventions Rails : modèles au singulier (`Walk`), tables et contrôleurs au pluriel (`walks`, `WalksController`), routes REST (`resources`).
- Ruby : 2 espaces d'indentation, `snake_case` pour les méthodes et variables, `CamelCase` pour les classes.
- JavaScript : `camelCase`, un contrôleur Stimulus par fonctionnalité.
- CSS : un fichier par composant dans `stylesheets/components/`, comme au Wagon.
- Noms dans le code en anglais, textes affichés en français.
- Code simple et lisible avant tout : pas d'abstraction prématurée. Commenter seulement ce qui n'est pas évident.
- Git : petits commits fréquents sur une branche, messages courts en anglais au présent (ex. `Add walk tracking page`).
- Ne jamais committer de secrets (mots de passe, clés API) : voir la règle sur les credentials plus haut.

## Règles de travail avec Claude
- **Toujours répondre en français.**
- Bootcamp du Wagon terminé en décembre 2026 : expliquer simplement ce que tu fais et pourquoi, mais garder les termes techniques en anglais (*migration*, *controller*, *pull request*…).
- Je construis en « vibe coding », mais je veux apprendre au passage : explique les notions nouvelles quand elles apparaissent.
- Avancer **par petites étapes**, une chose à la fois.
- **Demander mon accord avant** : toute grosse modification, l'ajout d'une dépendance (gem, package npm) et toute commande qui installe quelque chose.
- **Ne jamais perdre ni abîmer les balades enregistrées.** Demander mon accord avant toute opération qui touche aux données existantes (migration qui modifie ou supprime des données, tâche de recalcul, script sur la base…) ou à la production (Render, Neon, Cloudinary).
- **Une branche et une pull request par sujet**, jamais de commit direct sur `main`. Les tests doivent passer (`bin/rails test`, et la CI GitHub sur la pull request). C'est moi qui fusionne.
- Pas de fonctionnalité pour d'autres utilisateurs (inscription, partage, comptes multiples…) sans que je le demande.
- **Le dépôt est public** : aucun secret ni donnée personnelle dedans (mots de passe, clés, e-mails, adresses, vraies positions GPS dans les *fixtures*…).
- Privilégier les technologies du Wagon (HTML/CSS, JavaScript, Rails, PostgreSQL). Si une autre est vraiment plus adaptée, expliquer pourquoi avant de la proposer.
- À la fin de chaque étape : dire **comment tester le résultat moi-même** (commande à lancer, page à ouvrir, ce que je dois voir).
- Je suis sur Windows avec VS Code : donner les commandes adaptées (terminal Ubuntu/WSL pour Rails).
- Les commandes avec `sudo` (mot de passe), c'est moi qui les lance ; Claude vérifie le résultat ensuite.
- Dans un bloc de commandes à copier-coller, ne jamais mettre de ligne après `exec bash` (elle serait perdue) : `exec bash` seul, dans son propre bloc.

### Kanban
Le Kanban est le projet GitHub privé n° 6, « Gambade » (https://github.com/users/mickael-annequin/projects/6). Ses cartes sont des brouillons (*draft items*), pas des issues. Quand je dis « lis le Kanban » :

1. **Lire les cartes** (titre, contenu, `status`, `priorité`, lien de la PR et `id` de chaque carte) :
   ```bash
   gh project item-list 6 --owner @me --limit 100 --format json
   ```
2. **Ranger ce qui est fusionné** : pour chaque carte « À vérifier », regarder sa PR avec `gh pr view <lien de la PR> --json state`. Si elle est `MERGED`, passer la carte à « Fait ».
3. **Choisir la carte** : celle que je demande, sinon la première « À faire » par priorité (Haute, puis Moyenne, puis Basse), dans l'ordre de la liste. Sauter une carte qui en attend une autre ou qui est à faire par moi.
4. **La passer « En cours »** :
   ```bash
   gh project item-edit --project-id PVT_kwHOD0sGm84BxYyf --id <id de la carte> --field-id PVTSSF_lAHOD0sGm84BxYyfzhvRDqg --single-select-option-id cf8ef521
   ```
   Valeurs de `--single-select-option-id` : À faire `c6956436`, En cours `cf8ef521`, À vérifier `1d4780fd`, Fait `5bbd08db`.
5. **Coder directement** : lire la carte entière et les PR liées, vérifier que le code correspond encore à ce qu'elle décrit, puis coder et ouvrir la PR sans proposer de plan. **Exception** : si la carte touche aux données existantes ou à la base de données, proposer un plan court et attendre mon accord avant de coder. Les accords pour une dépendance, une installation ou la production restent nécessaires.
6. **Une branche et une PR par carte.** Une fois la PR ouverte, noter son lien dans la carte, puis passer la carte « À vérifier » :
   ```bash
   gh project item-edit --project-id PVT_kwHOD0sGm84BxYyf --id <id de la carte> --field-id PVTF_lAHOD0sGm84BxYyfzhvRDxw --text "<lien de la PR>"
   ```
7. **Ne jamais fusionner** : c'est moi qui décide. La carte passe à « Fait » seulement après la fusion.
8. Si un nouveau sujet apparaît en route, le signaler au lieu de l'ajouter à la PR.

Si GitHub répond qu'un identifiant n'existe pas, les colonnes ont été modifiées : les retrouver avec `gh project field-list 6 --owner @me --format json`. S'il manque un droit, je lance `gh auth refresh -h github.com -s project`.

Le dépôt est public et le Kanban privé : ne recopier le contenu d'aucune carte dans le dépôt ou dans une PR, et ne mentionner aucune faille non corrigée.
