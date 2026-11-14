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
}
