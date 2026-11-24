import 'demande.dart';
import 'trajet.dart';

/// Couleur d'un détour, selon les minutes ajoutées au trajet du conducteur.
enum CouleurDetour {
  vert,
  orange,
  rouge
}

/// Classe definissant les seuils de matchings (ecart maximum entre les heures de
/// départs souhaités et temps maximal d'un detour pour un chauffeur)
class ParametresMatching {
  const ParametresMatching({
    this.ecartMaxMin = 15,
    this.detourMaxMin = 20
  });

  final int ecartMaxMin;
  final int detourMaxMin;
}

/// Base commune des deux correspondances : les mesures (écart, détour,
/// heures estimées) et les règles du cahier qui en découlent (tranche
/// d'écart, couleur du détour)
abstract class MesuresCorrespondance {
  const MesuresCorrespondance({
    required this.ecartMin,
    required this.detourMin,
    required this.ramassageEstime,
    required this.deposeEstimee,
  });

  /// Écart en minutes entre l'heure estimée et l'heure souhaitée.
  final int ecartMin;

  /// Minutes ajoutées au trajet du chauffeur : trajet avec le passager moins
  /// trajet direct.
  final int detourMin;

  /// Heure estimée d'arrivée du chauffeur au ramassage.
  final DateTime ramassageEstime;

  /// Heure estimée à laquelle le passager est déposé.
  final DateTime deposeEstimee;

  /// Tranche d'écart pour le classement
  int get trancheEcart => ecartMin <= 5 ? 0 : (ecartMin <= 10 ? 1 : 2);

  /// Couleur du détour : vert 0-5 min, orange 6-10 min, rouge au-delà.
  CouleurDetour get couleur => switch (detourMin) {
    <= 5 => CouleurDetour.vert,
    <= 10 => CouleurDetour.orange,
    _ => CouleurDetour.rouge,
  };
}

/// Classe representant une demande de covoiturage
/// compatible avec le trajet du chauffeur (affichage cote chauffeur)
class Correspondance extends MesuresCorrespondance {
  const Correspondance({
    required this.demande,
    required super.ecartMin,
    required super.detourMin,
    required super.ramassageEstime,
    required super.deposeEstimee,
  });

  /// La demande proposée au chauffeur.
  final Demande demande;
}

/// Classe representant le trajet d'un chauffeur compatible avec
/// la demande de trajet d'un passager (affichage cote passager)
class CorrespondanceTrajet extends MesuresCorrespondance {
  const CorrespondanceTrajet({
    required this.trajet,
    required super.ecartMin,
    required super.detourMin,
    required super.ramassageEstime,
    required super.deposeEstimee,
  });

  /// Le trajet proposé au passager.
  final Trajet trajet;
}
