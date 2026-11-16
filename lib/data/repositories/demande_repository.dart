import '../../domain/models/demande.dart';
import '../services/firebase_service.dart';

/// Accès aux demandes de passagers.
class DemandeRepository {
  DemandeRepository({required this._firebaseService});

  final FirebaseDbService _firebaseService;

  /// Publie une nouvelle demande et retourne sa clé.
  Future<String> publierDemande(Demande demande) =>
      _firebaseService.ajouterDemande(demande.toMap());

  /// Écoute le flux des demandes et le transforme en objets [Demande].
  Stream<List<Demande>> demandes() => _firebaseService.ecouterDemandes().map(
    (donnees) => donnees.entries
        .map((e) => Demande.fromMap(e.key, e.value))
        .toList(),
  );

  /// Marque une demande comme jumelée (après acceptation par un conducteur).
  Future<void> marquerJumelee(String id) =>
      _firebaseService.majStatutDemande(id, StatutDemande.jumelee.name);
}
