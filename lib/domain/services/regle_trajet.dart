import '../models/trajet.dart';

/// Règles de gestion d'un trajet par son chauffeur.
abstract final class RegleTrajet {
  /// Trajet de [mesTrajets] qui part à la même date et heure que [dateHeure],
  /// ou null.
  ///
  /// Les trajets terminés et le trajet [saufId] (celui qu'on modifie) sont
  /// ignorés. Décision du projet : un seul départ par heure et par jour.
  static Trajet? conflitHoraire(
    List<Trajet> mesTrajets,
    DateTime dateHeure, {
    String? saufId,
  }) {
    for (final t in mesTrajets) {
      if (t.id == saufId || t.termine) continue;
      final d = t.dateHeure;
      if (d.year == dateHeure.year &&
          d.month == dateHeure.month &&
          d.day == dateHeure.day &&
          d.hour == dateHeure.hour &&
          d.minute == dateHeure.minute) {
        return t;
      }
    }
    return null;
  }

  /// Indique si [t] peut encore être modifié ou supprimé.
  static bool modifiable(Trajet t) => t.statut == StatutTrajet.planifie;

  /// Indique si l'heure et les adresses de [t] peuvent changer.
  ///
  /// Elles sont bloquées dès qu'un passager est accepté ; les places restent
  /// modifiables.
  static bool itineraireModifiable(Trajet t) =>
      modifiable(t) && t.passagersAcceptes.isEmpty;
}
