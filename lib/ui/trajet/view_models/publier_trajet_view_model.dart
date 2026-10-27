import 'package:flutter/foundation.dart';

import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/trajet.dart';

/// État et logique de l'écran « Publier un trajet ».
class PublierTrajetViewModel extends ChangeNotifier {

  PublierTrajetViewModel({required this._trajetRepository});

  final TrajetRepository _trajetRepository;

  bool _enCours = false;
  bool get enCours => _enCours;

  String? _erreur;
  String? get erreur => _erreur;

  /// Publie un trajet. Retourne `true` si la publication a réussi.
  Future<bool> publier({
    required String depart,
    required String arrivee,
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
      await _trajetRepository.publierTrajet(trajet);
      return true;
    } catch (_) {
      _erreur = 'Impossible de publier le trajet. Réessaie.';
      return false;
    } finally {
      _enCours = false;
      notifyListeners();
    }
  }
}