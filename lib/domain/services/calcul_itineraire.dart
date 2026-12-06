import '../models/lieu.dart';

/// Calcul d'itinéraire utilisé par le matching et les cartes.
///
/// L'implémentation de l'application est `ItineraireService` (Mapbox) ; les
/// tests utilisent une version factice.
abstract interface class CalculItineraire {

  /// Durées en secondes entre chaque paire de [points] consécutifs.
  Future<List<int>> dureesSegments(List<Lieu> points);

  /// Durées en secondes de chaque point de [points] vers chaque autre.
  ///
  /// `resultat[i][j]` va de `points[i]` à `points[j]` ; null si aucune route
  /// n'existe.
  Future<List<List<int?>>> matriceDurees(List<Lieu> points);

  /// Points de la route qui passe par [points], pour la dessiner sur une
  /// carte.
  Future<List<({double lat, double lng})>> traceRoute(List<Lieu> points);
}
