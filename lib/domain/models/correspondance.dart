import 'demande.dart';
import 'trajet.dart';

/// Couleur d'un détour, selon les minutes ajoutées au trajet du conducteur.
enum CouleurDetour { vert, orange, rouge }

/// Seuils du matching, en minutes.
///
/// Cahier : écart max 15 min et détour max 20 min (proposés, à confirmer).
/// Ils viendront plus tard du nœud `parametres`.
class ParametresMatching {
  const ParametresMatching({this.ecartMaxMin = 15, this.detourMaxMin = 20});

  /// Écart d'heure maximal accepté, en minutes.
  final int ecartMaxMin;

  /// Détour maximal accepté, en minutes.
  final int detourMaxMin;
}

/// Une demande compatible avec un trajet, avec les mesures qui servent à la
/// classer et à la colorer.
class Correspondance {
  const Correspondance({
    required this.demande,
    required this.ecartMin,
    required this.detourMin,
    required this.ramassageEstime,
    required this.deposeEstimee,
  });

  final Demande demande;

  /// Écart en minutes entre l'heure estimée et l'heure souhaitée (ramassage
  /// pour une demande « départ », dépose pour une demande « arrivée »).
  final int ecartMin;

  /// Minutes ajoutées au trajet du chauffeur : trajet avec le passager moins
  /// trajet direct (jamais négatif).
  final int detourMin;

  /// Heure estimée d'arrivée du chauffeur au ramassage.
  final DateTime ramassageEstime;

  /// Heure estimée à laquelle le passager est déposé.
  final DateTime deposeEstimee;

  /// Tranche d'écart : 0 = 0-5 min, 1 = 6-10 min, 2 = 11 min et plus (cahier).
  int get trancheEcart => ecartMin <= 5 ? 0 : (ecartMin <= 10 ? 1 : 2);

  /// Couleur du détour : vert 0-5 min, orange 6-10 min, rouge au-delà (cahier).
  CouleurDetour get couleur => switch (detourMin) {
    <= 5 => CouleurDetour.vert,
    <= 10 => CouleurDetour.orange,
    _ => CouleurDetour.rouge,
  };
}

/// Même chose côté passager : un trajet compatible avec une demande.
/// Les champs ont le même sens que dans [Correspondance].
class CorrespondanceTrajet {
  const CorrespondanceTrajet({
    required this.trajet,
    required this.ecartMin,
    required this.detourMin,
    required this.ramassageEstime,
    required this.deposeEstimee,
  });

  final Trajet trajet;
  final int ecartMin;
  final int detourMin;
  final DateTime ramassageEstime;
  final DateTime deposeEstimee;

  int get trancheEcart => ecartMin <= 5 ? 0 : (ecartMin <= 10 ? 1 : 2);

  CouleurDetour get couleur => switch (detourMin) {
    <= 5 => CouleurDetour.vert,
    <= 10 => CouleurDetour.orange,
    _ => CouleurDetour.rouge,
  };
}
