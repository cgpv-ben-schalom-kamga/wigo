import '../../domain/models/trajet.dart';
import '../services/firebase_service.dart';

class TrajetRepository {
  TrajetRepository({required this._firebaseService});

  final FirebaseDbService _firebaseService;

  /// Publication d'un nouveau trajet et ajout dans la bd
  Future<String> publierTrajet(Trajet trajet) =>
      _firebaseService.ajouterTrajet(trajet.toMap());

  /// Ecoute le flux des données brut du trajet en provenance de la bd
  /// transfoem ces derniers en une liste de donnée manipulable dans l'app
  Stream<List<Trajet>> trajets() => _firebaseService.ecouterTrajets().map(
        (donnees) => donnees.entries
        .map((e) => Trajet.fromMap(e.key, e.value))
        .toList(),
  );
}