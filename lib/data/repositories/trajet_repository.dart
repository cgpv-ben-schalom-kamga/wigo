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

  /// Accepte [passager] sur [trajet] : diminue les places restantes, ajoute
  /// le passager à la liste et persiste le trajet mis à jour. L'itinéraire
  /// principal (via [Trajet.pointsItineraire]) s'en trouve recalculé côté UI.
  Future<void> accepterPassager(Trajet trajet, PassagerAccepte passager) {
    final maj = trajet.copyWith(
      placesDisponibles: trajet.placesDisponibles - passager.nbPersonnes,
      passagersAcceptes: [...trajet.passagersAcceptes, passager],
    );
    return _firebaseService.majTrajet(trajet.id, maj.toMap());
  }
}
