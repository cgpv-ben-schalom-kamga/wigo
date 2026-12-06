import '../../domain/models/demande.dart';
import '../services/firebase_service.dart';

/// Accès aux demandes de passagers.
class DemandeRepository {
  DemandeRepository({required this._firebaseService});

  final FirebaseDbService _firebaseService;

  /// Publie [demande] et retourne sa clé.
  Future<String> publierDemande(Demande demande) =>
      _firebaseService.ajouterDemande(demande.toMap());

  /// Demandes publiées, mises à jour en temps réel.
  Stream<List<Demande>> demandes() => _firebaseService.ecouterDemandes().map(
    (donnees) {
      final maintenant = DateTime.now();
      return donnees.entries
          .map((e) => Demande.fromMap(e.key, e.value))
          .where((d) =>
              d.statut == StatutDemande.jumelee ||
              d.expireLe.isAfter(maintenant))
          .toList();
    },
  );

  /// Supprime la demande [id].
  ///
  /// Une valeur null efface le chemin dans Firebase.
  Future<void> supprimerDemande(String id) =>
      _firebaseService.majMultiple({'demandes/$id': null});

  /// Marque la demande [id] comme acceptée par un chauffeur.
  Future<void> marquerJumelee(String id) =>
      _firebaseService.majStatutDemande(id, StatutDemande.jumelee.name);
}
