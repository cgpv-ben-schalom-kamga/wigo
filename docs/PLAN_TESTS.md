# Wigo — Configuration et plan de tests (2 téléphones)

Téléphone **A** = chauffeur · Téléphone **B** = passager · un **PC** pour la console Firebase et la page web.
Cocher chaque case quand le résultat attendu est observé. Noter tout écart dans le journal (fiche de dépannage).

---

## Partie 1 — Configuration (à faire une fois, dans l'ordre)

### 1.1 Firebase (console)
- [ ] **Règles** : Realtime Database → *Règles* → coller tout `database.rules.json` → *Publier*.
  (nœuds `trajets`, `demandes`, `journal`, `positions`, `suivis`)
- [ ] **App Web** (pour la page de suivi) : Paramètres du projet → *Vos applications* → *Ajouter une application* → Web `</>`.
  Noter `apiKey`, `appId` (le `projectId` et le `databaseURL` sont déjà connus).
- [ ] Optionnel : vider `trajets`, `demandes`, `positions`, `suivis` avant la campagne (partir propre).

### 1.2 Android (une ligne à ajouter)
- [ ] `android/app/src/main/AndroidManifest.xml` : ajouter
  `<uses-permission android:name="android.permission.INTERNET"/>`
  (aujourd'hui elle n'existe que dans le manifeste *debug* : un APK *release* n'aurait pas de réseau).

### 1.3 `env.json` (racine du projet Flutter, ignoré par git)
```json
{
  "PLACES_API_KEY": "AIza…",
  "MAPBOX_TOKEN": "pk.…",
  "SUIVI_BASE_URL": "https://<ton-projet>.vercel.app"
}
```
- [ ] `SUIVI_BASE_URL` **sans `/` final** (l'app ajoute `/suivi/<jeton>`).
- [ ] Ces valeurs sont lues **à la compilation** : après tout changement, relancer / reconstruire l'app.

### 1.4 Page web — en local (`web/.env.local`)
```
NEXT_PUBLIC_FIREBASE_API_KEY=<apiKey de l'app Web>
NEXT_PUBLIC_FIREBASE_PROJECT_ID=wigo-covoiturage
NEXT_PUBLIC_FIREBASE_DATABASE_URL=https://wigo-covoiturage-default-rtdb.firebaseio.com
NEXT_PUBLIC_FIREBASE_APP_ID=<appId de l'app Web>
NEXT_PUBLIC_MAPBOX_TOKEN=pk.…
```
- [ ] `cd web` → `npm install` → `npm run dev` → ouvrir `http://localhost:3000` (page d'accueil Wigo).

### 1.5 Page web — sur Vercel (seulement le dossier `web/`)
- [ ] `cd web` puis `npx vercel link` (crée le projet Vercel ; le dossier courant = la racine du site).
- [ ] Ajouter les 5 variables de 1.4 : tableau de bord Vercel → *Settings* → *Environment Variables* (environnement *Production*),
  ou `npx vercel env add NOM production`.
- [ ] `npx vercel deploy --prod` → noter l'URL de production `https://<projet>.vercel.app`.
- [ ] Les variables `NEXT_PUBLIC_…` sont intégrées **au moment du build** : si tu les modifies, redéployer.
- [ ] Utiliser l'URL de **production** (les URL de prévisualisation peuvent exiger une connexion Vercel).
- [ ] Mettre cette URL dans `SUIVI_BASE_URL` (1.3), puis reconstruire l'app.
- [ ] Si ton jeton Mapbox a des restrictions d'URL : ajouter le domaine `*.vercel.app` dans le compte Mapbox.

### 1.6 Installer l'app sur les deux téléphones
- [ ] `flutter analyze` puis `flutter test` (doivent passer).
- [ ] Brancher A : `flutter run -d <idA> --dart-define-from-file=env.json` (`flutter devices` donne les id).
- [ ] Brancher B : même commande avec `<idB>`.
  Variante : `flutter build apk --release --dart-define-from-file=env.json`, puis installer
  `build/app/outputs/flutter-apk/app-release.apk` sur les deux (nécessite 1.2).
- [ ] Sur les deux : localisation activée, Internet actif, accepter la permission de position quand elle est demandée.

### 1.7 Données à préparer
- Choisir le **ramassage de B à moins de 5 min de voiture** de l'endroit où se trouve A : l'approche (point visible) se déclenche alors tout de suite.
- Heures : trajet de A dans ~10 min ; demande de B à la même heure (écart ≤ 15 min).

> Limite connue : le GPS du chauffeur n'est envoyé que **app au premier plan, écran allumé** (pas de suivi en arrière-plan dans le prototype).

---

## Partie 2 — Tests

### T1. Navigation et démarrage
- [ ] A et B : l'Accueil s'ouvre, carrousel d'annonces visible, barre du bas visible sur **tous** les écrans.
- [ ] Les 4 onglets (Accueil, Trajets, Demande, Carte) gardent leur état quand on change d'onglet.

### T2. Publier un trajet (A)
- [ ] Taper le départ → suggestions ; en choisir une → **marqueur vert + zoom**.
- [ ] Bouton « ma position » → adresse remplie, marqueur placé.
- [ ] Choisir la destination → **tracé bleu automatique**, la carte cadre l'itinéraire.
- [ ] Heure passée pour aujourd'hui → refus (« doit être dans le futur »).
- [ ] Places = 0 ou 9 → refus (« Entre 1 et 8 »).
- [ ] Publier → « Trajet publié ! » ; console : nouveau nœud sous `trajets` (`statut: planifie`).
- [ ] Mode avion pendant la publication → message d'erreur après ~10 s (pas de chargement infini).

### T3. Publier une demande (B)
- [ ] Même comportement carte (marqueur, zoom, tracé vert).
- [ ] « Partir à » / « Arriver à » ; personnes 0 ou 5 → refus ; heure passée → refus.
- [ ] Console : nœud sous `demandes` avec `statut: active` et `expireLe` = heure + 5 min.

### T4. Matching (A)
- [ ] Trajets → toucher le trajet → **Passagers compatibles** : la demande de B apparaît, couleur cohérente avec le détour.
- [ ] Une demande à une heure très différente (+1 h) n'apparaît **pas**.
- [ ] Carte → Chauffeur → choisir le trajet : itinéraire bleu, marqueur coloré de B + son itinéraire gris.

### T5. Acceptation (A)
- [ ] Toucher le marqueur de B → **bulle** au-dessus du marqueur (détour, ramassage, écart, Accepter).
- [ ] Accepter → l'itinéraire bleu **passe par le ramassage et la dépose de B** ; places −1 ; « Arrivée ~HH:MM » mise à jour.
- [ ] B disparaît des compatibles ; console : demande `statut: jumelee`, trajet → `passagersAcceptes[0].etat: enAttente`.

### T6. Vue passager avant le départ (B) — confidentialité
- [ ] Carte → Passager → choisir la demande : **seulement la route verte de B**.
- [ ] Sans rouvrir l'écran, juste après T5 : carte du bas « **Chauffeur trouvé** » + heure au ramassage.
- [ ] **Aucun** tracé, point de départ ou adresse du chauffeur visible (carte, bulle, carte du bas).

### T7. Lien de suivi
- [ ] B : « Partager le suivi à un proche » → lien affiché → Copier.
- [ ] Ouvrir le lien sur le PC : « **En attente du départ** », tronçon vert ramassage → dépose, pas de point.
- [ ] Console : `suivis/<jeton>` (avec `etat: enAttente`) et `trajets/<id>/suivis/<jeton>` = id de la demande.

### T8. Démarrer (A)
- [ ] Refuser la permission de position → message d'erreur, le trajet **reste planifié**.
- [ ] Accepter → « En cours · position partagée » ; console : `positions/<id>` se met à jour quand A bouge.
- [ ] Page web : « Le chauffeur se dirige vers le ramassage », **toujours pas de point**.

### T9. Approche (B)
- [ ] Si A est à plus de 5 min : carte du bas « Ton chauffeur est en route », **point caché**.
- [ ] À 5 min ou moins : « Ton chauffeur arrive », **point visible** + badge « En direct ».
- [ ] Toucher le point : bulle « Ton chauffeur · Au ramassage vers HH:MM » (aucune adresse).

### T10. À bord (A → B → web)
- [ ] A : bouton **À bord** sur la ligne de B.
- [ ] B : « En route vers ta destination », point visible.
- [ ] Page web : « **En direct** », point visible tant que A est sur le tronçon de B.

### T11. Déposé
- [ ] A : bouton **Déposé** → pastille verte cochée.
- [ ] B : « Trajet terminé » (déposé), **point caché**.
- [ ] Page web : « **Passager déposé** », plus de point.

### T12. Terminer
- [ ] A : Terminer → « Trajet terminé à HH:MM » ; GPS coupé (console : `positions/<id>` ne bouge plus).
- [ ] Page web : « **Terminé** » ; après 15 min : « **Lien expiré** ».

### T13. Réouverture pendant le trajet
- [ ] Refaire T8–T10, puis fermer complètement l'app de B après « À bord » et la rouvrir :
  la phase revient à « En route vers ta destination » (état relu depuis la base).

### T14. Deux passagers (B publie 2 demandes)
- [ ] A accepte les deux : itinéraire par les deux ramassages/déposes, places −2.
- [ ] Heure au ramassage du 2e passager > celle du 1er (elle compte les arrêts du 1er).

### T15. Nettoyage automatique
- [ ] Demande avec une heure dans ~2 min, jamais acceptée : après l'heure + 5 min, elle **n'apparaît plus** ;
  relancer l'app → console : supprimée de `demandes`.
- [ ] Trajet terminé (T12) depuis plus de 15 min : relancer l'app → copié dans `journal`, supprimé de `trajets`,
  `positions` et `suivis` vidés pour ce trajet, demandes liées supprimées ; le lien affiche « introuvable ».

### T16. Fonctions annoncées « à venir » (comportement attendu)
- [ ] Appeler / Message → message « à venir » (pas de numéro au modèle pour l'instant).

---

## Sources
- Firebase. (s. d.). *Understand Firebase Realtime Database Security Rules*. https://firebase.google.com/docs/database/security
- Firebase. (s. d.). *Learn more about web apps and Firebase* (objet de configuration). https://firebase.google.com/docs/web/learn-more
- Vercel. (2026). *Deploying a project from the CLI*. https://vercel.com/docs/projects/deploy-from-cli
- Vercel. (s. d.). *Environment variables*. https://vercel.com/docs/environment-variables
- Next.js. (s. d.). *Environment variables* (variables `NEXT_PUBLIC_` intégrées au build). https://nextjs.org/docs/app/guides/environment-variables
- Flutter. (s. d.). *Build and release an Android app*. https://docs.flutter.dev/deployment/android
- geolocator. (s. d.). pub.dev. https://pub.dev/packages/geolocator
