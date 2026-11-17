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
  /// Les demandes expirées non jumelées ne sont jamais renvoyées (elles
  /// attendent d'être effacées par le nettoyage).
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

  /// Marque une demande comme jumelée (acceptée par un chauffeur).
  Future<void> marquerJumelee(String id) =>
      _firebaseService.majStatutDemande(id, StatutDemande.jumelee.name);
}
