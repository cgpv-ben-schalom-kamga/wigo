import '../models/lieu.dart';

/// Port du domaine : calcule des durées de conduite entre des points.
///
/// Le matching dépend de cette interface et non d'un fournisseur précis :
/// côté data, [ItineraireService] l'implémente avec Mapbox Directions ;
/// en test, une version factice renvoie des durées choisies à l'avance.
abstract interface class CalculItineraire {
  /// Durées en secondes de chaque segment consécutif de [points], dans
  /// l'ordre : pour N points, N - 1 valeurs.
  ///
  /// Exemple : pour `[A, ramassage, dépose, B]`, renvoie
  /// `[A→ramassage, ramassage→dépose, dépose→B]`.
  Future<List<int>> dureesSegments(List<Lieu> points);

  /// Tracé de l'itinéraire passant par [points] : la suite des points
  /// (latitude, longitude) qui dessine la route, pour l'afficher sur une
  /// carte. Un tracé a beaucoup plus de points que [points] (il suit les
  /// rues), alors que [dureesSegments] n'en donne que les durées.
  Future<List<({double lat, double lng})>> traceRoute(List<Lieu> points);
}
