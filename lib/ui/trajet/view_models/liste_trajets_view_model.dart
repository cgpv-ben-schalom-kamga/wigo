import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/trajet_repository.dart';
import '../../../data/services/identite_service.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/regle_trajet.dart';

/// État de la liste des trajets disponibles.
class ListeTrajetsViewModel extends ChangeNotifier {
  ListeTrajetsViewModel({
    required this._trajetRepository,
    required IdentiteService identite,
  }) {
    _abonnement = _trajetRepository.trajets().listen(
      _surMiseAJour,
      onError: _surErreur,
    );
    identite.idAppareil().then((id) {
      if (_ferme) return;
      _monId = id;
      notifyListeners();
    });
  }

  final TrajetRepository _trajetRepository;

  /// Identifiant de l'appareil, ou null tant qu'il n'est pas lu.
  String? _monId;

  /// Indique si le view model a été libéré.
  bool _ferme = false;

  /// Indique si une suppression est en cours.
  bool _enTraitement = false;
  bool get enTraitement => _enTraitement;

  /// Indique si [t] a été publié depuis cet appareil et peut encore changer.
  bool gerable(Trajet t) =>
      _monId != null && t.chauffeurId == _monId && RegleTrajet.modifiable(t);

  /// Supprime [t] et retourne un message d'erreur, ou null si tout a réussi.
  Future<String?> supprimer(Trajet t) async {
    if (!gerable(t) || _enTraitement) return 'Ce trajet ne peut pas être supprimé.';
    _enTraitement = true;
    notifyListeners();
    try {
      await _trajetRepository
          .supprimerTrajet(t)
          .timeout(const Duration(seconds: 10));
      return null;
    } catch (e) {
      debugPrint('Suppression : $e');
      return 'Impossible de supprimer le trajet. Réessaie.';
    } finally {
      _enTraitement = false;
      if (!_ferme) notifyListeners();
    }
  }

  /// Abonnement aux trajets.
  late final StreamSubscription<List<Trajet>> _abonnement;

  /// Trajets non terminés, du départ le plus proche au plus lointain.
  List<Trajet> _trajets = const [];
  List<Trajet> get trajets => _trajets;

  /// Indique si les trajets sont en cours de chargement.
  bool _chargement = true;
  bool get chargement => _chargement;

  /// Message d'erreur à afficher, ou null.
  String? _erreur;
  String? get erreur => _erreur;

  /// Met à jour [trajets] à partir de [liste].
  void _surMiseAJour(List<Trajet> liste) {
    _trajets = liste.where((t) => !t.termine).toList()
      ..sort((a, b) => a.dateHeure.compareTo(b.dateHeure));
    _chargement = false;
    _erreur = null;
    notifyListeners();
  }

  /// Affiche une erreur de lecture des trajets.
  void _surErreur(Object _) {
    _chargement = false;
    _erreur = 'Impossible de charger les trajets.';
    notifyListeners();
  }

  @override
  void dispose() {
    _ferme = true;
    _abonnement.cancel();
    super.dispose();
  }
}