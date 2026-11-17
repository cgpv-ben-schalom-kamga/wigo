import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/trajet.dart';

/// View model de la liste des trajets : écoute Firebase en temps réel.
class ListeTrajetsViewModel extends ChangeNotifier {
  ListeTrajetsViewModel({required this._trajetRepository}) {
    _abonnement = _trajetRepository.trajets().listen(
      _surMiseAJour,
      onError: _surErreur,
    );
  }

  final TrajetRepository _trajetRepository;

  /// Abonnement au flux Firebase, à annuler à la fermeture.
  late final StreamSubscription<List<Trajet>> _abonnement;

  List<Trajet> _trajets = const [];
  List<Trajet> get trajets => _trajets;

  bool _chargement = true;
  bool get chargement => _chargement;

  String? _erreur;
  String? get erreur => _erreur;

  /// Reçoit la liste à jour et la trie du départ le plus proche au plus lointain.
  void _surMiseAJour(List<Trajet> liste) {
    // Les trajets terminés ne sont plus « disponibles ».
    _trajets = liste.where((t) => !t.termine).toList()
      ..sort((a, b) => a.dateHeure.compareTo(b.dateHeure));
    _chargement = false;
    _erreur = null;
    notifyListeners();
  }

  /// Mémorise un message d'erreur affichable.
  void _surErreur(Object _) {
    _chargement = false;
    _erreur = 'Impossible de charger les trajets.';
    notifyListeners();
  }

  @override
  void dispose() {
    _abonnement.cancel();
    super.dispose();
  }
}