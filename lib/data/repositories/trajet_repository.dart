import '../../domain/models/demande.dart';
import '../../domain/models/trajet.dart';
import '../services/firebase_service.dart';

/// Acces aux trajets 
class TrajetRepository {
  TrajetRepository({required this._firebaseService});

  final FirebaseDbService _firebaseService;

  /// Publication d'un nouveau trajet et ajout dans la bd
  Future<String> publierTrajet(Trajet trajet) =>
      _firebaseService.ajouterTrajet(trajet.toMap());

  /// Ecoute le flux des données brut du trajet en provenance de la bd
  /// transforme ces derniers en une liste de donnée manipulable dans l'app
  Stream<List<Trajet>> trajets() => _firebaseService.ecouterTrajets().map(
        (donnees) => donnees.entries
        .map((e) => Trajet.fromMap(e.key, e.value))
        .toList(),
  );

  /// Enregistre les champs modifiables d'un trajet (adresses, heure,
  /// places). Les autres champs (passagers, statut) ne sont pas réécrits.
  Future<void> modifierTrajet(Trajet trajet) =>
      _firebaseService.majTrajet(trajet.id, {
        'depart': trajet.depart.toMap(),
        'arrivee': trajet.arrivee.toMap(),
        'dateHeure': trajet.dateHeure.toIso8601String(),
        'placesDisponibles': trajet.placesDisponibles,
      });

  /// Supprime un trajet avec sa position et ses liens de suivi, et remet ses
  /// passagers en recherche, en une seule écriture.
  /// Cahier : si le chauffeur annule avant le trajet, le passager redevient
  /// disponible.
  Future<void> supprimerTrajet(Trajet trajet) =>
      _firebaseService.majMultiple({
        'trajets/${trajet.id}': null,
        'positions/${trajet.id}': null,
        for (final jeton in trajet.liensSuivi.keys) 'suivis/$jeton': null,
        for (final p in trajet.passagersAcceptes)
          'demandes/${p.demandeId}/statut': StatutDemande.active.name,
      });

  /// Ajoute un passager au trajet, retire ses places et enregistre.
  Future<void> accepterPassager(Trajet trajet, PassagerAccepte passager) {
    final maj = trajet.copyWith(
      placesDisponibles: trajet.placesDisponibles - passager.nbPersonnes,
      passagersAcceptes: [...trajet.passagersAcceptes, passager],
    );
    return _firebaseService.majTrajet(trajet.id, maj.toMap());
  }

  /// Passe le trajet a l'etat « en cours » et ouvre sa position publique.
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

  /// Passe le trajet a l'etat « terminé » et note l'heure de fin (le lien de suivi
  /// restera lisible 15 min après).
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

  /// Change l'état d'un passager (« À bord », « Déposé ») et le recopie sur
  /// ses liens de suivi, en une seule écriture.
  Future<void> majEtatPassager(
    Trajet trajet,
    String demandeId,
    EtatPassager etat,
  ) async {
    final i = trajet.passagersAcceptes.indexWhere((p) => p.demandeId == demandeId);
    if (i < 0) return;
    // Seul l'état de ce passager est écrit : le chauffeur et le passager
    // peuvent confirmer sans écraser le reste de la liste.
    await _firebaseService.majMultiple({
      'trajets/${trajet.id}/passagersAcceptes/$i/etat': etat.name,
      for (final lien in trajet.liensSuivi.entries)
        if (lien.value == demandeId) 'suivis/${lien.key}/etat': etat.name,
    });
  }

  /// Enregistre la position du chauffeur (à chaque relevé GPS).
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
