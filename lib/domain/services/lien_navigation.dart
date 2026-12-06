import '../models/lieu.dart';
import '../models/trajet.dart';

/// Lien Google Maps qui guide le chauffeur par ses arrêts restants.
///
/// Le départ est omis : Google Maps part de la position actuelle.
/// Source : https://developers.google.com/maps/documentation/urls/get-started
abstract final class LienNavigation {
  /// Nombre maximal d'arrêts intermédiaires accepté par Google Maps.
  static const maxArrets = 9;

  /// Arrêts qui restent au chauffeur de [t], dans l'ordre de [Trajet.arrets].
  ///
  /// Un ramassage reste tant que le passager attend ; une dépose, tant qu'il
  /// n'est pas déposé.
  static List<Lieu> arretsRestants(Trajet t) => [
    for (final a in t.arrets)
      if (a.ramassage && a.passager.etat == EtatPassager.enAttente)
        a.passager.depart
      else if (!a.ramassage && a.passager.etat != EtatPassager.depose)
        a.passager.arrivee,
  ];

  /// Lien de navigation vers l'arrivée de [t] par ses [maxArrets] premiers
  /// arrêts restants.
  static Uri googleMaps(Trajet t) {
    String coord(Lieu l) => '${l.lat},${l.lng}';
    final arrets = arretsRestants(t).take(maxArrets).map(coord).toList();
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': coord(t.arrivee),
      if (arrets.isNotEmpty) 'waypoints': arrets.join('|'),
      'travelmode': 'driving',
      'dir_action': 'navigate',
    });
  }
}
