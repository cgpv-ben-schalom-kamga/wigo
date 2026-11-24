import '../models/trajet.dart';

/// Règles de gestion d'un trajet par son chauffeur.
abstract final class RegleTrajet {
  /// Trajet de [mesTrajets] non terminé qui part le même jour à la même
  /// heure:minute que [dateHeure] (en ignorant [saufId], le trajet qu'on
  /// modifie) ; null s'il n'y en a pas.
  /// Décision du projet : un chauffeur ne peut pas avoir deux trajets actifs
  /// avec la même heure de départ le même jour.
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

  /// Vrai tant que le trajet peut être modifié ou supprimé (pas démarré).
  static bool modifiable(Trajet t) => t.statut == StatutTrajet.planifie;

  /// Vrai si l'heure et les adresses peuvent changer : seulement sans
  /// passager accepté (décision du projet ; les places restent modifiables).
  static bool itineraireModifiable(Trajet t) =>
      modifiable(t) && t.passagersAcceptes.isEmpty;
}
