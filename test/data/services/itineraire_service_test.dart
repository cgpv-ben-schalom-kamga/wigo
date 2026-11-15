import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wigo/data/services/itineraire_service.dart';
import 'package:wigo/domain/models/lieu.dart';

void main() {
  const a = Lieu(libelle: 'A', lat: 46.05, lng: -71.96);
  const b = Lieu(libelle: 'B', lat: 46.80, lng: -71.20);
  const c = Lieu(libelle: 'C', lat: 46.30, lng: -71.60);

  /// Réponse Mapbox minimale : une route dont les `legs` portent [durees].
  String reponseOk(List<int> durees) => jsonEncode({
    'code': 'Ok',
    'routes': [
      {
        'duration': durees.fold<int>(0, (somme, d) => somme + d),
        'legs': [
          for (final d in durees) {'duration': d},
        ],
      },
    ],
  });

  /// Réponse Mapbox avec une géométrie geojson (coordonnées lng,lat).
  String reponseTrace(List<List<double>> coords) => jsonEncode({
    'code': 'Ok',
    'routes': [
      {
        'geometry': {'type': 'LineString', 'coordinates': coords},
        'legs': [
          {'duration': 100},
        ],
      },
    ],
  });

  group('ItineraireService.traceRoute', () {
    test('convertit la géométrie geojson en points (lat, lng)', () async {
      final client = MockClient(
        (_) async => http.Response(
          reponseTrace([
            [-71.96, 46.05],
            [-71.80, 46.20],
            [-71.20, 46.80],
          ]),
          200,
        ),
      );
      final service = ItineraireService(client: client, token: 'test');

      final trace = await service.traceRoute([a, b]);

      expect(trace, hasLength(3));
      expect(trace.first.lat, 46.05);
      expect(trace.first.lng, -71.96);
      expect(trace.last.lat, 46.80);
    });

    test('demande overview=full et geometries=geojson', () async {
      late Uri url;
      final client = MockClient((requete) async {
        url = requete.url;
        return http.Response(
          reponseTrace([
            [-71.96, 46.05],
            [-71.20, 46.80],
          ]),
          200,
        );
      });
      final service = ItineraireService(client: client, token: 'test');

      await service.traceRoute([a, b]);

      expect(url.queryParameters['overview'], 'full');
      expect(url.queryParameters['geometries'], 'geojson');
    });

    test('propage une erreur de code Mapbox', () async {
      final client = MockClient(
        (_) async =>
            http.Response(jsonEncode({'code': 'NoRoute', 'routes': []}), 200),
      );
      final service = ItineraireService(client: client, token: 'test');

      expect(() => service.traceRoute([a, b]), throwsException);
    });
  });

  group('ItineraireService', () {
    test('renvoie une durée par segment, dans l\'ordre', () async {
      final client = MockClient(
        (_) async => http.Response(reponseOk([600, 300, 900]), 200),
      );
      final service = ItineraireService(client: client, token: 'test');

      expect(await service.dureesSegments([a, c, b, a]), [600, 300, 900]);
    });

    test('envoie les coordonnées en longitude,latitude séparées par ;', () async {
      late Uri url;
      final client = MockClient((requete) async {
        url = requete.url;
        return http.Response(reponseOk([100]), 200);
      });
      final service = ItineraireService(client: client, token: 'jeton');

      await service.dureesSegments([a, b]);

      expect(url.host, 'api.mapbox.com');
      expect(
        url.path,
        contains('/directions/v5/mapbox/driving/-71.96,46.05;-71.2,46.8'),
      );
      expect(url.queryParameters['access_token'], 'jeton');
    });

    test('lève une erreur si Mapbox répond un code autre que Ok', () async {
      final client = MockClient(
        (_) async =>
            http.Response(jsonEncode({'code': 'NoRoute', 'routes': []}), 200),
      );
      final service = ItineraireService(client: client, token: 'test');

      expect(() => service.dureesSegments([a, b]), throwsException);
    });

    test('lève une erreur HTTP si le statut n\'est pas 200', () async {
      final client = MockClient((_) async => http.Response('refus', 401));
      final service = ItineraireService(client: client, token: 'test');

      expect(() => service.dureesSegments([a, b]), throwsException);
    });

    test('refuse moins de deux points', () async {
      final client = MockClient((_) async => http.Response('', 200));
      final service = ItineraireService(client: client, token: 'test');

      expect(() => service.dureesSegments([a]), throwsArgumentError);
    });

    test('refuse de partir sans jeton', () async {
      final client = MockClient((_) async => http.Response('', 200));
      final service = ItineraireService(client: client, token: '');

      expect(() => service.dureesSegments([a, b]), throwsStateError);
    });
  });
}
