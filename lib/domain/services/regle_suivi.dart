import '../models/trajet.dart';

/// Étapes du suivi vues par le passager.
enum PhaseSuivi {
  /// Le chauffeur n'a pas encore démarré.
  attente,

  /// Démarré, mais à plus de 5 min du ramassage : point caché.
  enRoute,

  /// À 5 min ou moins du ramassage : point visible.
  approche,

  /// Passager à bord (confirmé par le chauffeur) : point visible.
  aBord,

  /// Passager déposé : point caché.
  depose,

  /// Trajet terminé.
  termine,
}

/// Quand le passager peut voir le chauffeur.
///
/// Cahier : heure d'arrivée toujours visible ; point du chauffeur seulement
/// quand il approche du ramassage, puis seulement sur le tronçon du passager.
/// Le passager ne voit jamais l'itinéraire ni le départ du chauffeur.
abstract final class RegleSuivi {
  /// Seuil d'approche en minutes (cahier : `suivi.approcheMin` = 5).
  static const approcheMin = 5;

  /// Filet de sécurité : si le chauffeur oublie « Déposé », le passager est
  /// considéré déposé quand le chauffeur passe à moins de 150 m de la dépose.
  static const arriveeDeposeM = 150.0;

  /// Vrai si le point du chauffeur peut être montré au passager.
  static bool pointVisible(PhaseSuivi phase) =>
      phase == PhaseSuivi.approche || phase == PhaseSuivi.aBord;

  /// Phase suivante selon le statut du trajet, l'état du passager confirmé
  /// par le chauffeur et les dernières mesures. Une phase ne recule jamais
  /// (sauf retour à « attente » si le trajet n'est pas démarré).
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
    // Une fois en approche, on y reste même si l'estimation remonte.
    if (proche || actuelle == PhaseSuivi.approche) return PhaseSuivi.approche;
    return PhaseSuivi.enRoute;
  }
}
