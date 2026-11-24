import '../models/lieu.dart';
import '../models/trajet.dart';

/// Lien de navigation Google Maps pour le chauffeur : les arrêts qui lui
/// restent, dans l'ordre de Wigo, puis l'arrivée. Le départ est omis :
/// Google Maps part alors de la position actuelle.
/// Source : https://developers.google.com/maps/documentation/urls/get-started
abstract final class LienNavigation {
  /// Nombre maximal d'arrêts intermédiaires accepté par Google Maps (hors
  /// navigateur mobile).
  static const maxArrets = 9;

  /// Arrêts restants : ramassage du passager s'il attend encore, puis sa
  /// dépose s'il n'est pas déposé.
  static List<Lieu> arretsRestants(Trajet t) => [
    for (final p in t.passagersAcceptes) ...[
      if (p.etat == EtatPassager.enAttente) p.depart,
      if (p.etat != EtatPassager.depose) p.arrivee,
    ],
  ];

  /// Lien qui ouvre la navigation guidée vers l'arrivée en passant par les
  /// arrêts restants (les [maxArrets] premiers).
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
