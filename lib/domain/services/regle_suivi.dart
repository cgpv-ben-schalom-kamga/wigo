import '../models/trajet.dart';

/// Étape du suivi du chauffeur, vue par le passager.
enum PhaseSuivi {
  /// Le chauffeur n'a pas encore démarré.
  attente,

  /// Démarré, à plus de [RegleSuivi.approcheMin] minutes du ramassage.
  enRoute,

  /// À [RegleSuivi.approcheMin] minutes ou moins du ramassage.
  approche,

  /// Passager à bord.
  aBord,

  /// Passager déposé.
  depose,

  /// Trajet terminé.
  termine,
}

/// Règles qui décident quand le passager voit le point du chauffeur.
///
/// Cahier d'analyse : le point n'apparaît qu'à l'approche du ramassage, puis
/// seulement sur le tronçon du passager ; jamais l'itinéraire ni le départ du
/// chauffeur.
abstract final class RegleSuivi {
  /// Seuil d'approche en minutes (cahier d'analyse : `suivi.approcheMin`).
  static const approcheMin = 5;

  /// Distance à la dépose sous laquelle le passager est considéré déposé.
  ///
  /// Sert si personne n'a confirmé la dépose.
  static const arriveeDeposeM = 150.0;

  /// Indique si le point du chauffeur peut être montré pendant [phase].
  static bool pointVisible(PhaseSuivi phase) =>
      phase == PhaseSuivi.approche || phase == PhaseSuivi.aBord;

  /// Phase qui suit [actuelle] selon le trajet et les dernières mesures.
  ///
  /// Une phase ne recule jamais, sauf retour à [PhaseSuivi.attente] tant que
  /// le trajet n'a pas démarré.
  static PhaseSuivi suivante({
    required PhaseSuivi actuelle,
    required StatutTrajet statut,
    required EtatPassager etat,
    int? minutesAuRamassage,
    double? distanceDeposeM,
  }) {
    if (statut == StatutTrajet.planifie) return PhaseSuivi.attente;
    if (statut == StatutTrajet.termine) return PhaseSuivi.termine;
    if (etat == EtatPassager.depose || actuelle == PhaseSuivi.depose) {
      return PhaseSuivi.depose;
    }
    if (etat == EtatPassager.aBord) {
      final arrive =
          distanceDeposeM != null && distanceDeposeM <= arriveeDeposeM;
      return arrive ? PhaseSuivi.depose : PhaseSuivi.aBord;
    }
    final proche =
        minutesAuRamassage != null && minutesAuRamassage <= approcheMin;
    // On reste en approche même si l'estimation remonte au-dessus du seuil.
    if (proche || actuelle == PhaseSuivi.approche) return PhaseSuivi.approche;
    return PhaseSuivi.enRoute;
  }
}
