import 'dart:convert';

import 'package:http/http.dart' as http;

/// Géocodage inverse : transforme des coordonnées en adresse lisible.
///
/// Source : https://developers.google.com/maps/documentation/geocoding/requests-reverse-geocoding
class GeocodageService {
  GeocodageService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _cle = String.fromEnvironment('PLACES_API_KEY');

  /// Adresse la plus précise trouvée pour le point ([lat], [lng]).
  Future<String> adresse({required double lat, required double lng}) async {
    if (_cle.isEmpty) {
      throw StateError('PLACES_API_KEY manquante (voir --dart-define).');
    }
    final reponse = await _client.get(
      Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
        'latlng': '$lat,$lng',
        'language': 'fr',
        'key': _cle,
      }),
    );
    if (reponse.statusCode != 200) {
      throw Exception('Géocodage : ${reponse.statusCode}');
    }
    final json = jsonDecode(reponse.body) as Map<String, Object?>;
    // Google répond 200 même en cas de refus : le vrai état est dans `status`.
    if (json['status'] != 'OK') {
      throw Exception('Géocodage : ${json['status']} ${json['error_message']}');
    }
    final resultats = json['results'] as List;
    if (resultats.isEmpty) {
      throw Exception('Géocodage : aucune adresse pour ce point.');
    }
    return (resultats.first as Map)['formatted_address'] as String;
  }
}