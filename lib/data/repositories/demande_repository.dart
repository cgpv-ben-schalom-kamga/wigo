import '../../domain/models/demande.dart';
import '../services/firebase_service.dart';

/// Accès aux demandes de passagers.
class DemandeRepository {
  DemandeRepository({required this._firebaseService});

  final FirebaseDbService _firebaseService;

  /// Publie une nouvelle demande et retourne sa clé.
  Future<String> publierDemande(Demande demande) =>
      _firebaseService.ajouterDemande(demande.toMap());
}