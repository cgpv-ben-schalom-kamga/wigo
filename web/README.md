# Wigo — page publique de suivi (Next.js)

Page ouverte par le **lien de suivi** qu'un passager partage à un proche depuis
l'application. Elle n'affiche que ce que le cahier autorise :

- le tronçon du passager (ramassage → dépose) et son tracé ;
- la position du chauffeur **seulement une fois le trajet démarré** (le bouton
  Démarrer dans l'app vaut consentement) ;
- au toucher du point : prénom et véhicule (jamais adresse, téléphone, plaque) ;
- après la fin : un résumé « Terminé » pendant 15 minutes, puis « Lien expiré ».

## Lancer en local

```bash
cd web
npm install
cp .env.example .env.local   # puis remplir les valeurs
npm run dev                  # http://localhost:3000
```

Un lien a la forme `http://localhost:3000/suivi/<token>` ; `<token>` est la clé
créée par l'app sous `suivis/`.

Dans l'app Flutter, l'URL de base vient de `SUIVI_BASE_URL` (env.json /
`--dart-define`). En développement sur téléphone réel, mets l'IP de ton PC
(ex. `http://192.168.1.20:3000`) plutôt que `localhost`.

## Données lues (Realtime Database)

- `suivis/{token}` : `trajetId`, `ramassage{lat,lng}`, `depose{lat,lng}`,
  `trace[[lat,lng]…]`, `chauffeur{prenom,vehicule}`, `creeLe`.
- `positions/{trajetId}` : `lat`, `lng`, `majLe`, `statut`
  (`planifie|enCours|termine`), `debutLe`, `finLe`.

La page n'écrit jamais et ne lit **jamais** `trajets` ni `demandes` (qui
contiennent les adresses). Les règles proposées sont dans
`../database.rules.json` : `suivis` n'est pas listable (lecture seulement par
jeton), `positions` est lisible ; `trajets` et `demandes` restent ouverts tant
que le prototype n'a pas d'authentification.

## Déploiement

Vercel ou n'importe quel hébergeur Next.js : définir les variables de
`.env.example` dans l'environnement du projet, puis mettre l'URL publique dans
`SUIVI_BASE_URL` côté app.
