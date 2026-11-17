import '../../domain/models/lieu.dart';
import '../../domain/models/trajet.dart';
import '../services/firebase_service.dart';

/// Création des liens de suivi qu'un passager partage à un proche.
///
/// Cahier : le lien ne contient que le tronçon du passager (ramassage →
/// dépose) et des infos publiques du chauffeur (prénom, véhicule) ; jamais
/// d'adresse complète, de téléphone ni de plaque.
class SuiviRepository {
  SuiviRepository({required this._firebaseService});

  final FirebaseDbService _firebaseService;

  /// Adresse de la page web de suivi (SUIVI_BASE_URL dans env.json).
  static const baseUrl = String.fromEnvironment(
    'SUIVI_BASE_URL',
    defaultValue: 'http://localhost:3000',
  );

  /// Enregistre le suivi et retourne l'URL à partager.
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
      // Tracé du tronçon seulement : liste de [lat, lng].
      'trace': [for (final p in trace) [p.lat, p.lng]],
      'chauffeur': {'prenom': chauffeurPrenom, 'vehicule': chauffeurVehicule},
      'creeLe': DateTime.now().toIso8601String(),
      // État du passager : la page web montre le point seulement « à bord ».
      'etat': etat.name,
    });
    // Jeton noté sur le trajet (avec la demande) : sert à mettre à jour
    // l'état du lien et à l'effacer avec le trajet.
    await _firebaseService.majMultiple({
      'trajets/$trajetId/suivis/$token': demandeId,
    });
    return '$baseUrl/suivi/$token';
  }
}
