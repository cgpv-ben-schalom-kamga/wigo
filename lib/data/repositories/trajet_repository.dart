import '../../domain/models/demande.dart';
import '../../domain/models/trajet.dart';
import '../services/firebase_service.dart';

/// Accès aux trajets et à la position des chauffeurs.
class TrajetRepository {
  TrajetRepository({required this._firebaseService});

  final FirebaseDbService _firebaseService;

  /// Publie [trajet] et retourne sa clé.
  Future<String> publierTrajet(Trajet trajet) =>
      _firebaseService.ajouterTrajet(trajet.toMap());

  /// Trajets publiés, mis à jour en temps réel.
  Stream<List<Trajet>> trajets() => _firebaseService.ecouterTrajets().map(
        (donnees) => donnees.entries
        .map((e) => Trajet.fromMap(e.key, e.value))
        .toList(),
  );

  /// Enregistre les adresses, l'heure et les places de [trajet].
  ///
  /// Les passagers et le statut ne sont pas réécrits.
  Future<void> modifierTrajet(Trajet trajet) =>
      _firebaseService.majTrajet(trajet.id, {
        'depart': trajet.depart.toMap(),
        'arrivee': trajet.arrivee.toMap(),
        'dateHeure': trajet.dateHeure.toIso8601String(),
        'placesDisponibles': trajet.placesDisponibles,
      });

  /// Supprime [trajet], sa position et ses liens de suivi.
  ///
  /// Cahier d'analyse : les demandes de ses passagers redeviennent actives.
  Future<void> supprimerTrajet(Trajet trajet) =>
      _firebaseService.majMultiple({
        'trajets/${trajet.id}': null,
        'positions/${trajet.id}': null,
        for (final jeton in trajet.liensSuivi.keys) 'suivis/$jeton': null,
        for (final p in trajet.passagersAcceptes)
          'demandes/${p.demandeId}/statut': StatutDemande.active.name,
      });

  /// Ajoute [passager] à [trajet] et retire les places qu'il occupe.
  ///
  /// [ordreArrets] remplace l'ordre des arrêts s'il est fourni.
  Future<void> accepterPassager(
    Trajet trajet,
    PassagerAccepte passager, {
    List<String>? ordreArrets,
  }) {
    final maj = trajet.copyWith(
      placesDisponibles: trajet.placesDisponibles - passager.nbPersonnes,
      passagersAcceptes: [...trajet.passagersAcceptes, passager],
      ordreArrets: ordreArrets,
    );
    return _firebaseService.majTrajet(trajet.id, maj.toMap());
  }

  /// Passe [trajet] en cours et crée sa position publique.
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

  /// Passe [trajet] à terminé et note l'heure de fin.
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

  /// Change l'état d'un passager et le recopie sur ses liens de suivi.
  Future<void> majEtatPassager(
    Trajet trajet,
    String demandeId,
    EtatPassager etat,
  ) async {
    final i = trajet.passagersAcceptes.indexWhere((p) => p.demandeId == demandeId);
    if (i < 0) return;
    // On écrit seulement l'état de ce passager pour ne pas écraser une
    // confirmation faite en même temps sur un autre téléphone.
    await _firebaseService.majMultiple({
      'trajets/${trajet.id}/passagersAcceptes/$i/etat': etat.name,
      for (final lien in trajet.liensSuivi.entries)
        if (lien.value == demandeId) 'suivis/${lien.key}/etat': etat.name,
    });
  }

  /// Enregistre la dernière position du chauffeur de [trajetId].
  Future<void> publierPosition(String trajetId, double lat, double lng) =>
      _firebaseService.majPosition(trajetId, {
        'lat': lat,
        'lng': lng,
        'majLe': DateTime.now().toIso8601String(),
      });

  /// Position du chauffeur de [trajetId] en temps réel, ou null.
  Stream<PositionChauffeur?> position(String trajetId) =>
      _firebaseService.ecouterPosition(trajetId).map((m) {
        if (m == null || m['lat'] == null || m['lng'] == null) return null;
        return PositionChauffeur.fromMap(m);
      });
}
