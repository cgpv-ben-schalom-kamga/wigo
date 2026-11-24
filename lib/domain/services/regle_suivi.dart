import '../models/trajet.dart';

/// Étapes du suivi du trajet du chauffeur vues par le passager.
enum PhaseSuivi {
  attente,
  enRoute,
  // À 5 min ou moins du ramassage
  approche,
  // Passager à bord (confirmé par le chauffeur)
  aBord,
  depose,
  termine,
}

/// Quand le passager peut voir le chauffeur.
///
/// Affichage du point du chauffeur seulement
/// quand il approche du ramassage, puis seulement sur le tronçon du passager.
/// Le passager ne voit jamais l'itinéraire ni le départ du chauffeur.
abstract final class RegleSuivi {
  /// Seuil d'approche en minutes.
  static const approcheMin = 5;

  /// Filet de sécurité : si le chauffeur oublie « Déposé », le passager est
  /// considéré déposé quand le chauffeur passe à moins de 150 m de la dépose.
  static const arriveeDeposeM = 150.0;

  /// Vrai si le point du chauffeur peut être montré au passager.
  static bool pointVisible(PhaseSuivi phase) =>
      phase == PhaseSuivi.approche || phase == PhaseSuivi.aBord;

  ///Determination de la phase suivante dans le suivi du trajet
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
    // Une fois en approche, on y reste même si l'estimation du temps depasse le seuil d'approche.
    if (proche || actuelle == PhaseSuivi.approche) return PhaseSuivi.approche;
    return PhaseSuivi.enRoute;
  }
}
