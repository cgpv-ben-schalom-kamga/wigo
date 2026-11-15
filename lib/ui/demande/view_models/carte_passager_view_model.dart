import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../../domain/services/matching_service.dart';

/// Un trajet compatible enrichi de son tracé (départ trajet → ramassage →
/// dépose → arrivée trajet), prêt à dessiner.
class TrajetTrace {
  const TrajetTrace({required this.correspondance, required this.trace});

  final CorrespondanceTrajet correspondance;
  final List<LatLng> trace;
}

/// Carte du passager : pour une demande choisie, affiche les trajets de
/// conducteurs compatibles (route tracée, marqueur coloré, sélection).
class CartePassagerViewModel extends ChangeNotifier {
  CartePassagerViewModel({
    required DemandeRepository demandeRepository,
    required TrajetRepository trajetRepository,
    required MatchingService matchingService,
    required CalculItineraire itineraire,
  }) : _trajetRepository = trajetRepository,
       _matching = matchingService,
       _itineraire = itineraire {
    _abonnement = demandeRepository.demandes().listen(
      _surDemandes,
      onError: _surErreurDemandes,
    );
  }

  final TrajetRepository _trajetRepository;
  final MatchingService _matching;
  final CalculItineraire _itineraire;
  late final StreamSubscription<List<Demande>> _abonnement;

  bool _ferme = false;
  int _calcul = 0;

  List<Demande> _demandes = const [];
  List<Demande> get demandes => _demandes;

  bool _chargementDemandes = true;
  bool get chargementDemandes => _chargementDemandes;

  Demande? _demandeChoisie;
  Demande? get demandeChoisie => _demandeChoisie;

  List<TrajetTrace> _trajets = const [];
  List<TrajetTrace> get trajets => _trajets;

  String? _trajetSelectionne;
  String? get trajetSelectionne => _trajetSelectionne;

  bool _chargementCarte = false;
  bool get chargementCarte => _chargementCarte;

  String? _erreur;
  String? get erreur => _erreur;

  void _surDemandes(List<Demande> liste) {
    // On ne propose que les demandes encore actives.
    _demandes = liste.where((d) => d.statut == StatutDemande.active).toList();
    _chargementDemandes = false;
    notifyListeners();
  }

  void _surErreurDemandes(Object _) {
    _chargementDemandes = false;
    _erreur = 'Impossible de charger les demandes.';
    notifyListeners();
  }

  void selectionnerTrajet(String? id) {
    _trajetSelectionne = id;
    notifyListeners();
  }

  Future<void> choisirDemande(Demande demande) async {
    _demandeChoisie = demande;
    _trajetSelectionne = null;
    _trajets = const [];
    _chargementCarte = true;
    _erreur = null;
    notifyListeners();
    final id = ++_calcul;
    try {
      final trajets = await _trajetRepository.trajets().first;
      final corr = await _matching.pourDemande(demande, trajets);
      final tracees = <TrajetTrace>[];
      for (final c in corr) {
        final trace = _versLatLng(
          await _itineraire.traceRoute([
            c.trajet.depart,
            demande.depart,
            demande.arrivee,
            c.trajet.arrivee,
          ]),
        );
        tracees.add(TrajetTrace(correspondance: c, trace: trace));
      }
      if (_ferme || id != _calcul) return;
      _trajets = tracees;
    } catch (e) {
      if (_ferme || id != _calcul) return;
      debugPrint('Carte passager : $e');
      _erreur = 'Impossible de calculer les itinéraires.';
    }
    if (_ferme || id != _calcul) return;
    _chargementCarte = false;
    notifyListeners();
  }

  List<LatLng> _versLatLng(List<({double lat, double lng})> pts) =>
      [for (final p in pts) LatLng(p.lat, p.lng)];

  @override
  void dispose() {
    _ferme = true;
    _abonnement.cancel();
    super.dispose();
  }
}
