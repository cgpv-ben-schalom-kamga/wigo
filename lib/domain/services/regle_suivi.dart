import '../models/trajet.dart';

/// Étapes du suivi vues par le passager.
enum PhaseSuivi {
  /// Le chauffeur n'a pas encore démarré.
  attente,

  /// Démarré, mais à plus de 5 min du ramassage : point caché.
  enRoute,

  /// À 5 min ou moins du ramassage : point visible.
  approche,

  /// Passager ramassé : point visible sur son tronçon.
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

  /// Distance à laquelle on considère le chauffeur arrivé au ramassage.
  static const arriveeRamassageM = 100.0;

  /// Distance à laquelle on considère le passager déposé.
  static const arriveeDeposeM = 150.0;

  /// Vrai si le point du chauffeur peut être montré au passager.
  static bool pointVisible(PhaseSuivi phase) =>
      phase == PhaseSuivi.approche || phase == PhaseSuivi.aBord;

  /// Phase suivante selon le statut du trajet et les dernières mesures. Une
  /// phase n'est jamais reculée (sauf retour à « attente » si le trajet n'est
  /// pas démarré).
  static PhaseSuivi suivante({
    required PhaseSuivi actuelle,
    required StatutTrajet statut,
    int? minutesAuRamassage,
    double? distanceRamassageM,
    double? distanceDeposeM,
  }) {
    if (statut == StatutTrajet.planifie) return PhaseSuivi.attente;
    if (statut == StatutTrajet.termine) return PhaseSuivi.termine;

    switch (actuelle) {
      case PhaseSuivi.depose:
      case PhaseSuivi.termine:
        return actuelle;
      case PhaseSuivi.aBord:
        final depose =
            distanceDeposeM != null && distanceDeposeM <= arriveeDeposeM;
        return depose ? PhaseSuivi.depose : PhaseSuivi.aBord;
      case PhaseSuivi.attente:
      case PhaseSuivi.enRoute:
      case PhaseSuivi.approche:
        if (distanceRamassageM != null &&
            distanceRamassageM <= arriveeRamassageM) {
          return PhaseSuivi.aBord;
        }
        final proche =
            minutesAuRamassage != null && minutesAuRamassage <= approcheMin;
        // Une fois en approche, on y reste même si l'estimation remonte.
        if (proche || actuelle == PhaseSuivi.approche) {
          return PhaseSuivi.approche;
        }
        return PhaseSuivi.enRoute;
    }
  }
}
