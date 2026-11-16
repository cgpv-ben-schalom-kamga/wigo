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

  /// Le chauffeur démarre son trajet : statut « en cours » + début. C'est son
  /// consentement au suivi : la position commence à être publiée ensuite.
  Future<void> demarrer(Trajet trajet) async {
    final maintenant = DateTime.now();
    final maj = trajet.copyWith(
      statut: StatutTrajet.enCours,
      debutLe: maintenant,
    );
    await _firebaseService.majTrajet(trajet.id, maj.toMap());
    await _firebaseService.majPosition(trajet.id, {
      'statut': StatutTrajet.enCours.name,
      'debutLe': maintenant.toIso8601String(),
      'finLe': null,
    });
  }

  /// Le chauffeur termine son trajet : statut « terminé » + fin. La page de
  /// suivi reste lisible 15 minutes après cette heure.
  Future<void> terminer(Trajet trajet) async {
    final maintenant = DateTime.now();
    final maj = trajet.copyWith(
      statut: StatutTrajet.termine,
      finLe: maintenant,
    );
    await _firebaseService.majTrajet(trajet.id, maj.toMap());
    await _firebaseService.majPosition(trajet.id, {
      'statut': StatutTrajet.termine.name,
      'finLe': maintenant.toIso8601String(),
    });
  }

  /// Publie la position du chauffeur (appelé à chaque relevé GPS).
  Future<void> publierPosition(String trajetId, double lat, double lng) =>
      _firebaseService.majPosition(trajetId, {
        'lat': lat,
        'lng': lng,
        'majLe': DateTime.now().toIso8601String(),
      });

  /// Position en direct d'un trajet, null tant qu'aucune n'a été publiée.
  Stream<PositionChauffeur?> position(String trajetId) =>
      _firebaseService.ecouterPosition(trajetId).map((m) {
        if (m == null || m['lat'] == null || m['lng'] == null) return null;
        return PositionChauffeur.fromMap(m);
      });
}
