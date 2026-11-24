import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/trajet_repository.dart';
import '../../../data/services/identite_service.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/regle_trajet.dart';

/// View model de la liste des trajets : écoute Firebase en temps réel et
/// permet au chauffeur de supprimer ses propres trajets.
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

  /// Identifiant de ce téléphone (null tant qu'il n'est pas lu).
  String? _monId;

  /// Vrai une fois l'écran fermé.
  bool _ferme = false;

  /// Vrai pendant une suppression.
  bool _enTraitement = false;
  bool get enTraitement => _enTraitement;

  /// Vrai si le trajet a été publié depuis ce téléphone et peut encore être
  /// modifié ou supprimé (pas démarré).
  bool gerable(Trajet t) =>
      _monId != null && t.chauffeurId == _monId && RegleTrajet.modifiable(t);

  /// Supprime [t] et remet ses passagers en recherche. Retourne un message
  /// d'erreur, ou null si la suppression a réussi.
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
    _ferme = true;
    _abonnement.cancel();
    super.dispose();
  }
}