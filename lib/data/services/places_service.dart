import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/models/suggestion_lieu.dart';

/// Appels à l'API Google Places (New) pour la saisie d'adresses.
///
/// Source : https://developers.google.com/maps/documentation/places/web-service/place-autocomplete
class PlacesService {
  PlacesService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _cle = String.fromEnvironment('PLACES_API_KEY');

  /// En-têtes de requête ; [masque] limite les champs renvoyés par Google.
  ///
  /// Source : https://developers.google.com/maps/documentation/places/web-service/choose-fields
  Map<String, String> _entetes([String? masque]) {
    if (_cle.isEmpty) {
      throw StateError('PLACES_API_KEY manquante (voir --dart-define).');
    }
    return {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': _cle,
      'X-Goog-FieldMask': ?masque,
    };
  }

  /// Suggestions d'adresses pour le texte saisi, autour d'un point.
  Future<List<SuggestionLieu>> autocompleter({
    required String texte,
    required String jeton,
    required double lat,
    required double lng,
    required double rayonM,
  }) async {
    final reponse = await _client.post(
      Uri.https('places.googleapis.com', '/v1/places:autocomplete'),
      headers: _entetes(),
      body: jsonEncode({
        'input': texte,
        'sessionToken': jeton,
        'languageCode': 'fr',
        'locationRestriction': {
          'circle': {
            'center': {'latitude': lat, 'longitude': lng},
            'radius': rayonM,
          },
        },
      }),
    );
    if (reponse.statusCode != 200) {
      throw Exception(
        'Places autocomplete : ${reponse.statusCode} ${reponse.body}',
      );
    }
    final json = jsonDecode(reponse.body) as Map<String, Object?>;
    final suggestions = (json['suggestions'] as List?) ?? const [];
    return suggestions
        .map((s) => (s as Map)['placePrediction'])
        .whereType<Map<Object?, Object?>>()
        .map(SuggestionLieu.fromMap)
        .toList();
  }

  /// Coordonnées du lieu choisi dans les suggestions.
  Future<({double lat, double lng})> coordonnees({
    required String placeId,
    required String jeton,
  }) async {
    final reponse = await _client.get(
      Uri.https('places.googleapis.com', '/v1/places/$placeId', {
        'sessionToken': jeton,
      }),
      headers: _entetes('location'),
    );
    if (reponse.statusCode != 200) {
      throw Exception('Places détails : ${reponse.statusCode}');
    }
    final json = jsonDecode(reponse.body) as Map<String, Object?>;
    final loc = json['location'] as Map;
    return (
    lat: (loc['latitude'] as num).toDouble(),
    lng: (loc['longitude'] as num).toDouble(),
    );
  }
}