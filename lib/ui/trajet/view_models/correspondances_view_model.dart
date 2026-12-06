import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../../domain/services/matching_service.dart';
import '../../../domain/services/ordre_arrets.dart';

/// État de la liste des demandes compatibles avec un trajet.
class CorrespondancesViewModel extends ChangeNotifier {
  CorrespondancesViewModel({
    required this._trajet,
    required DemandeRepository demandeRepository,
    required this._trajetRepository,
    required this._matchingService,
    required this._itineraire,
  }) : _demandeRepository = demandeRepository {
    _abonnement = demandeRepository.demandes().listen(
      _surDemandes,
      onError: _surErreur,
    );
  }

  Trajet _trajet;
  final DemandeRepository _demandeRepository;
  final TrajetRepository _trajetRepository;
  final MatchingService _matchingService;
  final CalculItineraire _itineraire;

  /// Abonnement aux demandes.
  late final StreamSubscription<List<Demande>> _abonnement;

  /// Dernières demandes reçues, pour recalculer après une acceptation.
  List<Demande> _demandes = const [];

  /// Numéro du dernier calcul, pour ignorer un résultat périmé.
  int _calcul = 0;

  /// Indique si le view model a été libéré.
  bool _ferme = false;

  /// Demandes compatibles, de la meilleure à la moins bonne.
  List<Correspondance> _correspondances = const [];
  List<Correspondance> get correspondances => _correspondances;

  /// Indique si la liste est en cours de calcul.
  bool _chargement = true;
  bool get chargement => _chargement;

  /// Indique si une acceptation est en cours.
  bool _enTraitement = false;
  bool get enTraitement => _enTraitement;

  /// Message d'erreur à afficher, ou null.
  String? _erreur;
  String? get erreur => _erreur;

  /// Trajet du chauffeur, mis à jour après chaque acceptation.
  Trajet get trajet => _trajet;

  /// Recalcule les demandes compatibles avec [demandes].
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

  /// Affiche une erreur de lecture des demandes.
  void _surErreur(Object _) {
    if (_ferme) return;
    _chargement = false;
    _erreur = 'Impossible de charger les demandes.';
    notifyListeners();
  }

  /// Accepte le passager de [c] et recalcule la liste.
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
      final avec = _trajet.copyWith(
        placesDisponibles: _trajet.placesDisponibles - passager.nbPersonnes,
        passagersAcceptes: [..._trajet.passagersAcceptes, passager],
      );
      final ordre = await OrdreArrets(_itineraire).calculer(avec);
      await _trajetRepository.accepterPassager(
        _trajet,
        passager,
        ordreArrets: ordre,
      );
      await _demandeRepository.marquerJumelee(passager.demandeId);
      _trajet = avec.copyWith(ordreArrets: ordre);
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
