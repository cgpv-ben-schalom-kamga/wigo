import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/matching_service.dart';

/// Pour un trajet donné, écoute les demandes en temps réel et recalcule les
/// correspondances à chaque changement. Permet aussi d'accepter un passager :
/// le trajet est mis à jour (places, passagers acceptés, donc itinéraire
/// principal) et la demande passe à « jumelée ».
class CorrespondancesViewModel extends ChangeNotifier {
  CorrespondancesViewModel({
    required Trajet trajet,
    required DemandeRepository demandeRepository,
    required TrajetRepository trajetRepository,
    required this._matchingService,
  })  : _trajet = trajet,
        _demandeRepository = demandeRepository,
        _trajetRepository = trajetRepository {
    _abonnement = demandeRepository.demandes().listen(
      _surDemandes,
      onError: _surErreur,
    );
  }

  Trajet _trajet;
  final DemandeRepository _demandeRepository;
  final TrajetRepository _trajetRepository;
  final MatchingService _matchingService;

  late final StreamSubscription<List<Demande>> _abonnement;

  /// Dernière liste de demandes reçue, pour recalculer après une acceptation.
  List<Demande> _demandes = const [];

  int _calcul = 0;
  bool _ferme = false;

  List<Correspondance> _correspondances = const [];
  List<Correspondance> get correspondances => _correspondances;

  bool _chargement = true;
  bool get chargement => _chargement;

  bool _enTraitement = false;
  bool get enTraitement => _enTraitement;

  String? _erreur;
  String? get erreur => _erreur;

  Trajet get trajet => _trajet;

  Future<void> _surDemandes(List<Demande> demandes) async {
    _demandes = demandes;
    final id = ++_calcul;
    try {
      final resultat = await _matchingService.pourTrajet(_trajet, demandes);
      if (_ferme || id != _calcul) return;
      _correspondances = resultat;
      _erreur = null;
    } catch (e) {
      if (_ferme || id != _calcul) return;
      debugPrint('Matching : $e');
      _erreur = 'Impossible de calculer les correspondances.';
    }
    _chargement = false;
    notifyListeners();
  }

  void _surErreur(Object _) {
    if (_ferme) return;
    _chargement = false;
    _erreur = 'Impossible de charger les demandes.';
    notifyListeners();
  }

  /// Accepte le passager de [c] : persiste le trajet mis à jour, marque la
  /// demande jumelée, puis recalcule la liste (places à jour, demande sortie).
  Future<void> accepter(Correspondance c) async {
    if (_enTraitement) return;
    final passager = PassagerAccepte(
      demandeId: c.demande.id,
      depart: c.demande.depart,
      arrivee: c.demande.arrivee,
      nbPersonnes: c.demande.nbPersonnes,
    );
    _enTraitement = true;
    _erreur = null;
    notifyListeners();
    try {
      await _trajetRepository.accepterPassager(_trajet, passager);
      await _demandeRepository.marquerJumelee(passager.demandeId);
      _trajet = _trajet.copyWith(
        placesDisponibles: _trajet.placesDisponibles - passager.nbPersonnes,
        passagersAcceptes: [..._trajet.passagersAcceptes, passager],
      );
      _enTraitement = false;
      await _surDemandes(_demandes);
    } catch (e) {
      if (_ferme) return;
      debugPrint('Acceptation : $e');
      _enTraitement = false;
      _erreur = 'Impossible d\'accepter ce passager.';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _ferme = true;
    _abonnement.cancel();
    super.dispose();
  }
}
