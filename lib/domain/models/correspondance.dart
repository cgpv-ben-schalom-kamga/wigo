import 'demande.dart';
import 'trajet.dart';

/// Couleur d'un détour, selon les minutes ajoutées au trajet du conducteur.
enum CouleurDetour { vert, orange, rouge }

/// Seuils du matching.
///
/// PROVISOIRE : ces valeurs viendront plus tard du nœud `parametres`
/// (cahier : écart max 15 min et détour max 20 min proposés, à confirmer).
class ParametresMatching {
  const ParametresMatching({this.ecartMaxMin = 15, this.detourMaxMin = 20});

  /// Écart d'heure maximal accepté, en minutes.
  final int ecartMaxMin;

  /// Détour maximal accepté, en minutes.
  final int detourMaxMin;
}

/// Une demande de passager compatible avec un trajet, et les mesures qui
/// servent à la classer et à la colorer.
class Correspondance {
  const Correspondance({
    required this.demande,
    required this.ecartMin,
    required this.detourMin,
    required this.ramassageEstime,
    required this.deposeEstimee,
  });

  final Demande demande;

  /// Écart absolu, en minutes, entre l'heure estimée et l'heure souhaitée :
  /// heure de ramassage pour une demande « départ », heure de dépose pour
  /// une demande « arrivée ».
  final int ecartMin;

  /// Minutes ajoutées au trajet du conducteur par le ramassage et la dépose
  /// (trajet avec le passager moins trajet direct ; jamais négatif).
  final int detourMin;

  /// Heure estimée à laquelle le conducteur atteint le point de ramassage.
  final DateTime ramassageEstime;

  /// Heure estimée à laquelle le passager est déposé.
  final DateTime deposeEstimee;

  /// Tranche d'écart du cahier : 0 = 0-5 min, 1 = 6-10 min, 2 = 11 min et plus.
  int get trancheEcart => ecartMin <= 5 ? 0 : (ecartMin <= 10 ? 1 : 2);

  /// Code couleur du cahier : vert 0-5 min, orange 6-10 min, rouge au-delà.
  CouleurDetour get couleur => switch (detourMin) {
    <= 5 => CouleurDetour.vert,
    <= 10 => CouleurDetour.orange,
    _ => CouleurDetour.rouge,
  };
}

/// Symétrique de [Correspondance], côté passager : un trajet de conducteur
/// compatible avec une demande, et les mesures qui servent à le classer.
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
