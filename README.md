# Gambade 🐶

Application « compagnon de balade » pour mon chien, pensée pour le téléphone et installable en PWA.
En ligne sur https://gambade.onrender.com (compte unique, pas d'inscription publique).

## Ce que fait l'appli

- **Suivi GPS en direct** d'une balade : chrono, distance, trajet sur une carte. L'écran reste allumé, et les points sont sauvegardés dans le téléphone pour pouvoir reprendre une balade interrompue.
- **Rencontres** : un bouton « +1 chien » qui note le lieu, avec nom et ressenti facultatifs, et un carnet d'amis.
- **Moments de jeu et de baignade**, humeur et notes de balade, météo automatique.
- **Photos** placées sur le trajet grâce à leur heure de prise de vue.
- **Historique et statistiques** par semaine et par mois, carte globale de tous les trajets.
- **Suivi santé** du chien : vaccins, vermifuge, anti-puces, visites véto, poids.
- Une balade peut aussi être saisie ou corrigée à la main.

Une app Android (Capacitor, dans `mobile/`) emballe le site pour suivre le GPS en arrière-plan.

## Stack

- Ruby 3.4 · Ruby on Rails 8.1 · PostgreSQL
- Hotwire (Turbo + Stimulus), importmap, Bootstrap 5 + SCSS (dartsass)
- Devise (connexion), Mapbox GL JS (cartes), Chart.js (graphiques)
- Active Storage + Cloudinary (photos), Open-Meteo (météo)
- Hébergement : Render (appli) + Neon (base PostgreSQL)
- Capacitor (app Android)

## Lancer en local

Prérequis : Ruby 3.4.11, PostgreSQL et Node.

1. Démarrer PostgreSQL (sous WSL/Ubuntu) :
   ```bash
   sudo service postgresql start
   ```
2. Créer un fichier `.env` à la racine (il est ignoré par Git) avec les clés des services :
   ```
   MAPBOX_API_KEY=...
   CLOUDINARY_URL=cloudinary://...
   ```
3. Installer les gems et préparer la base (création, migrations et compte de développement) :
   ```bash
   bundle install
   bin/rails db:prepare
   bin/rails db:seed
   ```
4. Lancer le serveur et la compilation du CSS :
   ```bash
   bin/dev
   ```
5. Ouvrir http://localhost:3000 et se connecter avec `dev@gambade.test` / `password` (compte de développement uniquement).

## Lancer les tests

```bash
bin/rails test
```

La CI GitHub lance aussi, sur chaque pull request, les tests, RuboCop (`bin/rubocop`), Brakeman (`bin/brakeman`) et bundler-audit (`bin/bundler-audit`).
