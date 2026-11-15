import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../../domain/services/matching_service.dart';

/// Une correspondance enrichie du tracé de son itinéraire (départ du chauffeur
/// → ramassage → dépose → arrivée), prête à dessiner sur la carte.
class CorrespondanceTracee {
  const CorrespondanceTracee({required this.correspondance, required this.trace});

  final Correspondance correspondance;
  final List<LatLng> trace;
}

/// Carte du chauffeur : pour un trajet choisi, calcule sa route et les
/// passagers compatibles (avec leurs itinéraires) à afficher sur la carte.
class CarteChauffeurViewModel extends ChangeNotifier {
  CarteChauffeurViewModel({
    required TrajetRepository trajetRepository,
    required DemandeRepository demandeRepository,
    required MatchingService matchingService,
    required CalculItineraire itineraire,
  }) : _demandeRepository = demandeRepository,
       _matching = matchingService,
       _itineraire = itineraire {
    _abonnement = trajetRepository.trajets().listen(
      _surTrajets,
      onError: _surErreurTrajets,
    );
  }

  final DemandeRepository _demandeRepository;
  final MatchingService _matching;
  final CalculItineraire _itineraire;
  late final StreamSubscription<List<Trajet>> _abonnement;

  bool _ferme = false;

  /// Numéro du dernier calcul : un résultat périmé (trajet changé entre-temps)
  /// est ignoré.
  int _calcul = 0;

  List<Trajet> _trajets = const [];
  List<Trajet> get trajets => _trajets;

  bool _chargementTrajets = true;
  bool get chargementTrajets => _chargementTrajets;

  Trajet? _trajetChoisi;
  Trajet? get trajetChoisi => _trajetChoisi;

  /// Tracé de la route du chauffeur (départ → arrivée), sans passager.
  List<LatLng> _routeBase = const [];
  List<LatLng> get routeBase => _routeBase;

  List<CorrespondanceTracee> _correspondances = const [];
  List<CorrespondanceTracee> get correspondances => _correspondances;

  String? _demandeSelectionnee;
  String? get demandeSelectionnee => _demandeSelectionnee;

  bool _chargementCarte = false;
  bool get chargementCarte => _chargementCarte;

  String? _erreur;
  String? get erreur => _erreur;

  void _surTrajets(List<Trajet> liste) {
    _trajets = liste;
    _chargementTrajets = false;
    notifyListeners();
  }

  void _surErreurTrajets(Object _) {
    _chargementTrajets = false;
    _erreur = 'Impossible de charger les trajets.';
    notifyListeners();
  }

  /// Sélectionne (ou désélectionne) un passager pour mettre en évidence son
  /// itinéraire.
  void selectionnerDemande(String? id) {
    _demandeSelectionnee = id;
    notifyListeners();
  }

  /// Calcule la route du trajet et les itinéraires des passagers compatibles.
  Future<void> choisirTrajet(Trajet trajet) async {
    _trajetChoisi = trajet;
    _demandeSelectionnee = null;
    _routeBase = const [];
    _correspondances = const [];
    _chargementCarte = true;
    _erreur = null;
    notifyListeners();
    final id = ++_calcul;
    try {
      final demandes = await _demandeRepository.demandes().first;
      final corr = await _matching.pourTrajet(trajet, demandes);
      final base = _versLatLng(
        await _itineraire.traceRoute([trajet.depart, trajet.arrivee]),
      );
      final tracees = <CorrespondanceTracee>[];
      for (final c in corr) {
        final trace = _versLatLng(
          await _itineraire.traceRoute([
            trajet.depart,
            c.demande.depart,
            c.demande.arrivee,
            trajet.arrivee,
          ]),
        );
        tracees.add(
          CorrespondanceTracee(correspondance: c, trace: trace),
        );
      }
      if (_ferme || id != _calcul) return;
      _routeBase = base;
      _correspondances = tracees;
    } catch (e) {
      if (_ferme || id != _calcul) return;
      // Cause typique : MAPBOX_TOKEN absent ou appel d'itinéraire refusé.
      debugPrint('Carte chauffeur : $e');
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
