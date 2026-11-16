import '../../domain/models/lieu.dart';
import '../services/firebase_service.dart';

/// Liens de suivi partageables à un tiers.
///
/// Un suivi ne contient que ce que le tiers a le droit de voir (cahier) : le
/// tronçon du passager (ramassage → dépose) et son tracé, l'id du trajet pour
/// lire la position publique, et des infos publiques sur le chauffeur
/// (prénom, véhicule). Jamais les adresses complètes du trajet du chauffeur,
/// ni téléphone, ni plaque.
class SuiviRepository {
  SuiviRepository({required this._firebaseService});

  final FirebaseDbService _firebaseService;

  /// Base de l'URL publique (page Next.js). Définie via --dart-define /
  /// env.json : SUIVI_BASE_URL. Valeur par défaut pour le développement local.
  static const baseUrl = String.fromEnvironment(
    'SUIVI_BASE_URL',
    defaultValue: 'http://localhost:3000',
  );

  /// Crée le suivi et retourne l'URL à partager.
  Future<String> creer({
    required String demandeId,
    required String trajetId,
    required Lieu ramassage,
    required Lieu depose,
    required List<({double lat, double lng})> trace,
    required String chauffeurPrenom,
    required String chauffeurVehicule,
  }) async {
    final token = await _firebaseService.creerSuivi({
      'demandeId': demandeId,
      'trajetId': trajetId,
      'ramassage': {'lat': ramassage.lat, 'lng': ramassage.lng},
      'depose': {'lat': depose.lat, 'lng': depose.lng},
      // Tracé du tronçon seulement : liste de [lat, lng].
      'trace': [for (final p in trace) [p.lat, p.lng]],
      'chauffeur': {'prenom': chauffeurPrenom, 'vehicule': chauffeurVehicule},
      'creeLe': DateTime.now().toIso8601String(),
    });
    return '$baseUrl/suivi/$token';
  }
}
