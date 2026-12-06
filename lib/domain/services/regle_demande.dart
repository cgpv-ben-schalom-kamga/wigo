import '../models/demande.dart';

/// Règles de gestion d'une demande par son passager.
abstract final class RegleDemande {
  /// Demande active de [mesDemandes] identique à [nouvelle], ou null.
  ///
  /// Identique : même départ, même destination, même type d'heure, même
  /// heure à la minute et même nombre de personnes. Décision du projet :
  /// plusieurs demandes différentes restent permises sur un même appareil.
  static Demande? doublon(List<Demande> mesDemandes, Demande nouvelle) {
    for (final d in mesDemandes) {
      if (d.statut != StatutDemande.active) continue;
      if (_memeLieu(d.depart.lat, d.depart.lng, nouvelle.depart.lat,
              nouvelle.depart.lng) &&
          _memeLieu(d.arrivee.lat, d.arrivee.lng, nouvelle.arrivee.lat,
              nouvelle.arrivee.lng) &&
          d.typeHeure == nouvelle.typeHeure &&
          _memeMinute(d.heureSouhaitee, nouvelle.heureSouhaitee) &&
          d.nbPersonnes == nouvelle.nbPersonnes) {
        return d;
      }
    }
    return null;
  }

  /// Indique si [d] peut être supprimée par son passager.
  ///
  /// Une demande acceptée par un chauffeur est liée à son trajet : elle
  /// n'est effacée qu'avec lui.
  static bool supprimable(Demande d) => d.statut == StatutDemande.active;

  /// Indique si deux points sont le même lieu, à environ 1 m près.
  static bool _memeLieu(double lat1, double lng1, double lat2, double lng2) =>
      (lat1 - lat2).abs() < 0.00001 && (lng1 - lng2).abs() < 0.00001;

  /// Indique si [a] et [b] tombent à la même minute.
  static bool _memeMinute(DateTime a, DateTime b) =>
      a.year == b.year &&
      a.month == b.month &&
      a.day == b.day &&
      a.hour == b.hour &&
      a.minute == b.minute;
}
