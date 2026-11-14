import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/trajet.dart';

import '../../../data/repositories/lieu_repository.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/suggestion_lieu.dart';

/// État et logique de l'écran « Publier un trajet ».
class PublierTrajetViewModel extends ChangeNotifier {

  PublierTrajetViewModel({
    required this._trajetRepository,
    required this._lieuRepository,
  });

  final TrajetRepository _trajetRepository;
  final LieuRepository _lieuRepository;

  bool _enCours = false;
  bool get enCours => _enCours;

  String? _erreur;
  String? get erreur => _erreur;

  Future<List<SuggestionLieu>> rechercherLieux(String texte) =>
      _lieuRepository.rechercher(texte);
  Future<Lieu> choisirLieu(SuggestionLieu s) => _lieuRepository.choisir(s);

  Future<Lieu> lieuActuel() => _lieuRepository.lieuActuel();

  Future<void> ouvrirParametres() => _lieuRepository.ouvrirParametres();

  /// Publie un trajet. Retourne `true` si la publication a réussi.
  Future<bool> publier({
    required Lieu depart,
    required Lieu arrivee,
    required DateTime dateHeure,
    required int placesDisponibles,
  }) async {
    _enCours = true;
    _erreur = null;
    notifyListeners();
    try {
      // L'id reste vide : Firebase génère la vraie clé avec push().
      final trajet = Trajet(
        id: '',
        depart: depart,
        arrivee: arrivee,
        dateHeure: dateHeure,
        placesDisponibles: placesDisponibles,
      );
      // Firebase met l'écriture en file hors-ligne sans jamais répondre :
      // le timeout coupe l'attente pour ne pas bloquer le spinner.
      await _trajetRepository
          .publierTrajet(trajet)
          .timeout(const Duration(seconds: 10));
      return true;
    } on TimeoutException {
      _erreur = 'Connexion trop lente. Vérifie ton réseau et réessaie.';
      return false;
    } catch (_) {
      _erreur = 'Impossible de publier le trajet. Réessaie.';
      return false;
    } finally {
      _enCours = false;
      notifyListeners();
    }
  }
}