import '../models/lieu.dart';

/// Calcul d'itinéraire utilisé par le matching et les cartes.
///
/// Implémenté par [ItineraireService] (Mapbox Directions) ; les tests
/// utilisent une version factice.
abstract interface class CalculItineraire {
  /// Durée en secondes de chaque segment entre deux points consécutifs.
  /// Ex. `[A, ramassage, dépose, B]` → `[A→ramassage, ramassage→dépose, dépose→B]`.
  Future<List<int>> dureesSegments(List<Lieu> points);

  /// Points (latitude, longitude) qui dessinent la route passant par
  /// [points], pour l'afficher sur une carte.
  Future<List<({double lat, double lng})>> traceRoute(List<Lieu> points);
}
