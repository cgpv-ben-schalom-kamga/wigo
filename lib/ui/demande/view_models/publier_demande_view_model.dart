import 'package:flutter/foundation.dart';

import 'dart:async';
import '../../../data/repositories/demande_repository.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/suggestion_lieu.dart';
import '../../../data/repositories/lieu_repository.dart';

/// État et logique de l'écran « Je cherche un trajet ».
class PublierDemandeViewModel extends ChangeNotifier {
  PublierDemandeViewModel({
    required this._demandeRepository,
    required this._lieuRepository,
  });

  final DemandeRepository _demandeRepository;
  final LieuRepository _lieuRepository;

  // PROVISOIRE : ces valeurs viendront plus tard du nœud `parametres`
  // (demande.maxPersonnes et demande.expirationApresMin).
  static const maxPersonnes = 4;
  static const _expirationApresMin = 5;

  bool _enCours = false;
  bool get enCours => _enCours;

  String? _erreur;
  String? get erreur => _erreur;

  Future<List<SuggestionLieu>> rechercherLieux(String texte) =>
      _lieuRepository.rechercher(texte);

  Future<Lieu> choisirLieu(SuggestionLieu s) => _lieuRepository.choisir(s);

  Future<Lieu> lieuActuel() => _lieuRepository.lieuActuel();

  Future<void> ouvrirParametres() => _lieuRepository.ouvrirParametres();

  /// Publie une demande. Retourne `true` si la publication a réussi.
  Future<bool> publier({
    required Lieu depart,
    required Lieu arrivee,
    required TypeHeure typeHeure,
    required DateTime heureSouhaitee,
    required int nbPersonnes,
  }) async {
    // Une demande dans le passé n'aurait aucun sens.
    if (!heureSouhaitee.isAfter(DateTime.now())) {
      _erreur = 'L’heure souhaitée doit être dans le futur.';
      notifyListeners();
      return false;
    }
    _enCours = true;
    _erreur = null;
    notifyListeners();
    try {
      final maintenant = DateTime.now();
      final demande = Demande(
        id: '', // Firebase génère la vraie clé avec push().
        depart: depart,
        arrivee: arrivee,
        typeHeure: typeHeure,
        heureSouhaitee: heureSouhaitee,
        nbPersonnes: nbPersonnes,
        statut: StatutDemande.active,
        creeLe: maintenant,
        expireLe: heureSouhaitee.add(
          const Duration(minutes: _expirationApresMin),
        ),
      );
      await _demandeRepository
          .publierDemande(demande)
          .timeout(const Duration(seconds: 10));
      return true;
    } on TimeoutException {
      _erreur = 'Connexion trop lente. Vérifie ton réseau et réessaie.';
      return false;
    } catch (_) {
      _erreur = 'Impossible de publier la demande. Réessaie.';
      return false;
    } finally {
      _enCours = false;
      notifyListeners();
    }
  }
}