import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/models/lieu.dart';
import '../../domain/services/calcul_itineraire.dart';

/// Calcul d'itinéraire avec l'API Mapbox Directions.
///
/// Un seul appel suffit pour plusieurs points : Mapbox renvoie une durée par
/// segment.
/// Source : https://docs.mapbox.com/api/navigation/directions/
class ItineraireService implements CalculItineraire {
  ItineraireService({http.Client? client, String? token})
    : _client = client ?? http.Client(),
      _token = token ?? const String.fromEnvironment('MAPBOX_TOKEN');

  final http.Client _client;

  /// Jeton Mapbox, lu dans `env.json` ou injecté par les tests.
  final String _token;

  /// Profil de calcul, sans trafic.
  ///
  /// Les durées restent les mêmes d'un appel à l'autre, donc le classement
  /// du matching est stable.
  static const _profil = 'mapbox/driving';

  @override
  Future<List<int>> dureesSegments(List<Lieu> points) async {
    // Une durée par segment, dans routes[0].legs[*].duration.
    final legs = (await _premiereRoute(points, {'overview': 'false'}))['legs']
        as List;
    return legs.map((l) => ((l as Map)['duration'] as num).round()).toList();
  }

  @override
  Future<List<({double lat, double lng})>> traceRoute(List<Lieu> points) async {
    // overview=full et geometries=geojson donnent la route complète, en
    // points [longitude, latitude].
    final route = await _premiereRoute(points, {
      'overview': 'full',
      'geometries': 'geojson',
    });
    final coordonnees =
        ((route['geometry'] as Map)['coordinates'] as List);
    return coordonnees.map((c) {
      final paire = c as List;
      return (
        lat: (paire[1] as num).toDouble(),
        lng: (paire[0] as num).toDouble(),
      );
    }).toList();
  }

  /// Première route proposée par Mapbox pour [points].
  ///
  /// Lève une erreur si le jeton manque, s'il y a moins de deux points ou si
  /// Mapbox refuse la demande.
  Future<Map<Object?, Object?>> _premiereRoute(
    List<Lieu> points,
    Map<String, String> options,
  ) async {
    if (_token.isEmpty) {
      throw StateError('MAPBOX_TOKEN manquant (voir --dart-define).');
    }
    if (points.length < 2) {
      throw ArgumentError('Au moins deux points sont nécessaires.');
    }
    // Mapbox attend des paires « longitude,latitude » séparées par « ; ».
    final coordonnees = points.map((p) => '${p.lng},${p.lat}').join(';');
    final reponse = await _client
        .get(
          Uri.https('api.mapbox.com', '/directions/v5/$_profil/$coordonnees', {
            'access_token': _token,
            ...options,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (reponse.statusCode != 200) {
      throw Exception('Itinéraire : ${reponse.statusCode}');
    }
    final json = jsonDecode(reponse.body) as Map<String, Object?>;
    // Mapbox répond 200 même en cas de refus : le vrai état est dans `code`.
    if (json['code'] != 'Ok') {
      throw Exception('Itinéraire : ${json['code']}');
    }
    final routes = json['routes'] as List;
    if (routes.isEmpty) {
      throw Exception('Itinéraire : aucun trajet trouvé.');
    }
    return routes.first as Map<Object?, Object?>;
  }
}
