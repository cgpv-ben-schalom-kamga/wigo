import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/matching_service.dart';

/// Pour un trajet donné, écoute les demandes en temps réel et recalcule les
/// correspondances à chaque changement.
class CorrespondancesViewModel extends ChangeNotifier {
  CorrespondancesViewModel({
    required Trajet trajet,
    required DemandeRepository demandeRepository,
    required MatchingService matchingService,
  }) : _trajet = trajet,
       _matching = matchingService {
    _abonnement = demandeRepository.demandes().listen(
      _surDemandes,
      onError: _surErreur,
    );
  }

  final Trajet _trajet;
  final MatchingService _matching;

  /// Abonnement au flux Firebase, à annuler à la fermeture.
  late final StreamSubscription<List<Demande>> _abonnement;

  /// Numéro du dernier calcul lancé : si une nouvelle liste de demandes
  /// arrive pendant un calcul, le résultat du calcul précédent est ignoré.
  int _calcul = 0;

  /// Vrai après dispose() : plus aucune notification ne doit partir.
  bool _ferme = false;

  List<Correspondance> _correspondances = const [];
  List<Correspondance> get correspondances => _correspondances;

  bool _chargement = true;
  bool get chargement => _chargement;

  String? _erreur;
  String? get erreur => _erreur;

  Trajet get trajet => _trajet;

  /// Nouvelle liste de demandes reçue : relance le matching.
  Future<void> _surDemandes(List<Demande> demandes) async {
    final id = ++_calcul;
    try {
      final resultat = await _matching.pourTrajet(_trajet, demandes);
      if (_ferme || id != _calcul) return;
      _correspondances = resultat;
      _erreur = null;
    } catch (e) {
      if (_ferme || id != _calcul) return;
      // Cause typique : MAPBOX_TOKEN absent ou appel d'itinéraire refusé.
      debugPrint('Matching : $e');
      _erreur = 'Impossible de calculer les correspondances.';
    }
    _chargement = false;
    notifyListeners();
  }

  /// Erreur du flux Firebase lui-même.
  void _surErreur(Object _) {
    if (_ferme) return;
    _chargement = false;
    _erreur = 'Impossible de charger les demandes.';
    notifyListeners();
  }

  @override
  void dispose() {
    _ferme = true;
    _abonnement.cancel();
    super.dispose();
  }
}
