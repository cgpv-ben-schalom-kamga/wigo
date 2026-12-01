import '../../domain/models/lieu.dart';
import '../../domain/models/trajet.dart';
import '../services/firebase_service.dart';

/// Création des liens de suivi qu'un passager partage à un proche.
///
/// Le lien ne contient que le tronçon du passager et les informations
/// publiques du chauffeur.
class SuiviRepository {
  SuiviRepository({required this._firebaseService});

  final FirebaseDbService _firebaseService;

  /// Adresse de la page web de suivi, lue dans `env.json`.
  static const baseUrl = String.fromEnvironment(
    'SUIVI_BASE_URL',
    defaultValue: 'http://localhost:3000',
  );

  /// Enregistre un lien de suivi et retourne l'adresse à partager.
  Future<String> creer({
    required String demandeId,
    required String trajetId,
    required Lieu ramassage,
    required Lieu depose,
    required List<({double lat, double lng})> trace,
    required String chauffeurPrenom,
    required String chauffeurVehicule,
    EtatPassager etat = EtatPassager.enAttente,
  }) async {
    final token = await _firebaseService.creerSuivi({
      'demandeId': demandeId,
      'trajetId': trajetId,
      'ramassage': {'lat': ramassage.lat, 'lng': ramassage.lng},
      'depose': {'lat': depose.lat, 'lng': depose.lng},
      // Points [lat, lng] du tronçon ramassage → dépose.
      'trace': [for (final p in trace) [p.lat, p.lng]],
      'chauffeur': {'prenom': chauffeurPrenom, 'vehicule': chauffeurVehicule},
      'creeLe': DateTime.now().toIso8601String(),
      // La page web ne montre le chauffeur que si le passager est à bord.
      'etat': etat.name,
    });
    // Le jeton est noté sur le trajet pour mettre le lien à jour, puis
    // l'effacer avec lui.
    await _firebaseService.majMultiple({
      'trajets/$trajetId/suivis/$token': demandeId,
    });
    return '$baseUrl/suivi/$token';
  }
}
