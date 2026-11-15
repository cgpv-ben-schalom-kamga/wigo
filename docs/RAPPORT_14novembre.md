# Wigo — rapport de la séance autonome du 14 novembre 2026

Travail fait sur des branches git **locales** (aucun push). Tu es laissé sur la
branche la plus avancée (`feature/liste-couleurs`), qui contient tout.

## Commits (du plus ancien au plus récent)

| Branche | Commit | Contenu |
|---|---|---|
| main | 6a82567 | Icônes de l'app (Android + iOS) — travail du 7 nov, non commité |
| main | a9c74b9 | 5 correctifs de validation du 8 nov (focus, heure passée, timeout, GPS, adresse introuvable) |
| feature/itineraire-service | e7934c2 | Port `CalculItineraire` + `ItineraireService` (Mapbox Directions, durées par segment) + 6 tests |
| feature/matching | 5b49bea | `Correspondance`, `MatchingService` (filtres, détour, écart, seuils, tri, couleurs) + `ecouterDemandes()` + 22 tests |
| feature/liste-couleurs | dacac56 | Écran « Passagers compatibles » (view model temps réel + liste colorée) + route |

Les branches s'enchaînent : `main → itineraire-service → matching → liste-couleurs`.
Pour tout intégrer : `git checkout main && git merge feature/liste-couleurs`.

## Ce que je N'AI PAS pu vérifier (à faire en premier)

Aucun SDK Dart/Flutter n'était accessible depuis mon environnement (réseau
restreint). Le code n'a donc **pas été compilé**. Dans l'ordre :

1. `flutter pub get`
2. `flutter analyze` — corrige toute erreur avant d'aller plus loin.
3. `flutter test` — 28 tests attendus verts (6 itinéraire + 22 matching).
   Les valeurs attendues ont été vérifiées par un portage Python indépendant.
4. Ajouter `MAPBOX_TOKEN` dans `env.json` (à côté de `PLACES_API_KEY`).
5. `flutter run` sur le téléphone, puis le scénario ci-dessous.

## Scénario de vérification à l'écran

1. Publier un **trajet** (ex. Victoriaville → Québec, départ dans 1 h).
2. Publier une **demande** dont le départ est proche de celui du trajet et
   l'heure souhaitée à ± 10 min.
3. Ouvrir « Trajets (test) », toucher le trajet → écran « Passagers compatibles ».
   - Attendu : la demande apparaît, pastille **verte ou orange**, ramassage
     estimé plausible, détour et écart en minutes.
4. Publier une 2e demande très éloignée (ex. Montréal) → **ne doit pas**
   apparaître (détour > 20 min).
5. Publier une 3e demande avec heure souhaitée à + 40 min → **ne doit pas**
   apparaître (écart > 15 min).
6. Couper le réseau et rouvrir l'écran → message d'erreur, pas de blocage.

## Décisions prises (à valider ou renverser)

- Profil Mapbox **driving** (sans trafic) pour un classement stable.
- Écart d'une demande « départ » mesuré à l'heure de **ramassage** estimée
  (plus juste que l'heure de départ du conducteur ; identique si même point).
- Seuils provisoires en dur : écart max 15 min, détour max 20 min
  (`ParametresMatching`), à déplacer dans le nœud `parametres`.
- `git config core.autocrlf true` posé dans le dépôt pour neutraliser le bruit
  CRLF (84 faux fichiers modifiés → 30 vrais).

## Journal

`docs/Journal_MAJ_14novembre.docx` = ton journal du 7 nov + sections du 8 nov
(correctifs) et du 14 nov (itinéraire, matching, UI, 3 dépannages, sources).
Si tu as modifié ton journal depuis le 7, reporte ces deux sections dans ta
version. Le dossier `docs/` n'est pas ajouté à git : à toi de décider.
