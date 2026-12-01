import 'demande.dart';
import 'trajet.dart';

/// Couleur d'un détour selon les minutes ajoutées au trajet du chauffeur.
enum CouleurDetour {
  vert,
  orange,
  rouge
}

/// Seuils au-delà desquels une correspondance est écartée.
///
/// Cahier d'analyse : écart max 15 min, détour max 20 min (proposés).
class ParametresMatching {
  const ParametresMatching({
    this.ecartMaxMin = 15,
    this.detourMaxMin = 20
  });

  final int ecartMaxMin;
  final int detourMaxMin;
}

/// Mesures communes aux deux sens du matching.
///
/// La tranche d'écart et la couleur du détour sont calculées ici une seule
/// fois pour [Correspondance] et [CorrespondanceTrajet].
abstract class MesuresCorrespondance {
  const MesuresCorrespondance({
    required this.ecartMin,
    required this.detourMin,
    required this.ramassageEstime,
    required this.deposeEstimee,
  });

  /// Écart en minutes entre l'heure estimée et l'heure souhaitée.
  final int ecartMin;

  /// Minutes ajoutées au trajet du chauffeur par ce passager.
  ///
  /// Durée avec le passager moins durée du trajet direct, jamais négative.
  final int detourMin;

  /// Heure estimée d'arrivée du chauffeur au ramassage.
  final DateTime ramassageEstime;

  /// Heure estimée à laquelle le passager est déposé.
  final DateTime deposeEstimee;

  /// Tranche d'écart utilisée pour le classement : 0 (0-5 min), 1 (6-10 min)
  /// ou 2 (au-delà).
  int get trancheEcart => ecartMin <= 5 ? 0 : (ecartMin <= 10 ? 1 : 2);

  /// Couleur du détour : vert 0-5 min, orange 6-10 min, rouge au-delà.
  CouleurDetour get couleur => switch (detourMin) {
    <= 5 => CouleurDetour.vert,
    <= 10 => CouleurDetour.orange,
    _ => CouleurDetour.rouge,
  };
}

/// Demande de passager compatible avec le trajet d'un chauffeur.
class Correspondance extends MesuresCorrespondance {
  const Correspondance({
    required this.demande,
    required super.ecartMin,
    required super.detourMin,
    required super.ramassageEstime,
    required super.deposeEstimee,
  });

  /// Demande proposée au chauffeur.
  final Demande demande;
}

/// Trajet de chauffeur compatible avec la demande d'un passager.
class CorrespondanceTrajet extends MesuresCorrespondance {
  const CorrespondanceTrajet({
    required this.trajet,
    required super.ecartMin,
    required super.detourMin,
    required super.ramassageEstime,
    required super.deposeEstimee,
  });

  /// Trajet proposé au passager.
  final Trajet trajet;
}
