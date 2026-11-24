# Wigo — rapport de la séance autonome (nuit du 14-15 novembre 2026)

Tout en branches git **locales** (aucun push). Chaque fonction sur **sa propre
branche**, pour pouvoir isoler ou annuler si une partie cloche.

## ⚠️ À FAIRE EN PREMIER AU RÉVEIL

Rien n'a été compilé ni testé à l'écran par l'assistant (pas de Flutter dans
son environnement). Dans l'ordre, sur la branche `feature/carte-passager`
(la plus complète) :

1. `flutter pub get`
2. `flutter analyze`  → corrige toute erreur avant d'aller plus loin.
3. `flutter test`     → ~38 tests (itinéraire, matching trajet, matching passager).
4. `flutter run`      → vérification visuelle (voir plus bas).

Si `analyze` signale une erreur, c'est la base à régler ; les écrans de carte
sont ceux à surveiller (flutter_map, non compilé ici).

## Les branches

| Branche | Contenu | Testable |
|---|---|---|
| `feature/carte` | migration **flutter_map** (abandon Mapbox natif, bloqué par AGP 9), barre de nav sur tous les écrans, **carte chauffeur**, localisation robuste | UI non testée ; logique oui |
| `feature/matching-passager` | `MatchingService.pourDemande` + modèle `CorrespondanceTrajet` + **8 tests** | ✅ logique (vérifiée Python) |
| `feature/accepter` | bouton **Accepter** un passager (statut → `jumelee`) | logique simple |
| `feature/carte-passager` | **vue passager** (carte des trajets compatibles) — inclut matching-passager + carte | UI non testée |

`feature/carte-passager` contient le matching passager et la carte chauffeur.
`feature/accepter` est indépendante (à fusionner séparément).

## Vérification visuelle (après analyze + test verts)

### Carte chauffeur (onglet Carte)
1. Choisis un trajet dans le menu → sa route en bleu s'affiche.
2. Les passagers compatibles : marqueur coloré (vert/orange/rouge) au point de
   ramassage, itinéraire gris.
3. Touche un marqueur → son itinéraire s'allume dans sa couleur.

### Accepter (onglet Trajets → un trajet → Passagers compatibles)
1. Bouton « Accepter » sur un passager.
2. Le passager disparaît de la liste (statut jumelee → sort du matching).

### Vue passager (onglet Demande → icône carte en haut à droite)
1. Choisis une de tes demandes.
2. Marqueur bleu à ton point de ramassage ; marqueur voiture coloré au départ
   de chaque trajet compatible, itinéraire gris, qui s'allume à la sélection.

## Décisions prises (à valider ou renverser)

- **flutter_map** au lieu du SDK Mapbox natif (bloqué par AGP 9 / Gradle 9).
  Tuiles Mapbox + Directions Mapbox → reste « via Mapbox ». Choix réversible :
  la branche `feature/carte` isole la migration.
- Précision GPS **high** (au lieu de best) : plus rapide à capter, moins de
  « position introuvable » en intérieur.
- Chaque fonction sur sa branche (ta demande).

## Ce qui reste (NON fait cette nuit — trop gros/risqué à l'aveugle)

- **Suivi en temps réel** de la position du chauffeur sur la carte (pilier 2).
- **Lien de partage externe** (page Next.js consultable sans compte).
- **Chat** passager-chauffeur (prévu en dernier).
- **Centrage auto** de la carte sur le trajet choisi (pour l'instant, vue
  Victoriaville ; on panne à la main). Facile à ajouter ensuite.

## Rappel environnement

Le SDK Flutter a été déplacé vers `C:\dev\flutter` (chemin sans espace) pour
régler l'échec du build (hook native-assets d'objective_c). `local.properties`
pointe déjà dessus. Vérifie que PATH et l'IDE pointent bien sur `C:\dev\flutter`.
