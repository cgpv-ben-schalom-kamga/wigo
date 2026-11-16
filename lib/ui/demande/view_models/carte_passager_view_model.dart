import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/calcul_itineraire.dart';

/// Carte du passager : pour une de ses demandes, affiche uniquement sa propre
/// route. Les trajets des chauffeurs ne sont pas montrés ; c'est seulement
/// lorsqu'un chauffeur a accepté la demande que son marqueur apparaît, avec
/// son itinéraire et une estimation de son arrivée au point de ramassage
/// (suivi). La détection est vivante : dès que le flux des trajets contient
/// une acceptation pour la demande choisie, la carte se met à jour.
class CartePassagerViewModel extends ChangeNotifier {
  CartePassagerViewModel({
    required DemandeRepository demandeRepository,
    required TrajetRepository trajetRepository,
    required this._itineraire,
  }) {
    _abonnementDemandes = demandeRepository.demandes().listen(
      _surDemandes,
      onError: _surErreur,
    );
    _abonnementTrajets = trajetRepository.trajets().listen(
      _surTrajets,
      onError: _surErreur,
    );
  }

  final CalculItineraire _itineraire;
  late final StreamSubscription<List<Demande>> _abonnementDemandes;
  late final StreamSubscription<List<Trajet>> _abonnementTrajets;

  bool _ferme = false;
  int _calcul = 0;
  int _calculSuivi = 0;

  List<Demande> _demandes = const [];
  /// Demandes du passager encore pertinentes (actives ou déjà jumelées).
  List<Demande> get demandes => _demandes;

  List<Trajet> _trajets = const [];

  bool _chargementDemandes = true;
  bool get chargementDemandes => _chargementDemandes;

  Demande? _demandeChoisie;
  Demande? get demandeChoisie => _demandeChoisie;

  /// Tracé de la route du passager (départ → arrivée).
  List<LatLng> _traceMoi = const [];
  List<LatLng> get traceMoi => _traceMoi;

  /// Trajet du chauffeur qui a accepté la demande choisie, s'il y en a un.
  Trajet? _chauffeur;
  Trajet? get chauffeur => _chauffeur;

  /// Itinéraire principal du chauffeur (il passe par le ramassage).
  List<LatLng> _traceChauffeur = const [];
  List<LatLng> get traceChauffeur => _traceChauffeur;

  /// Position affichée du chauffeur. Première implémentation : son point de
  /// départ (le suivi GPS en direct viendra ensuite).
  LatLng? get positionChauffeur => _chauffeur == null
      ? null
      : LatLng(_chauffeur!.depart.lat, _chauffeur!.depart.lng);

  /// Heure estimée d'arrivée du chauffeur au point de ramassage.
  DateTime? _arriveeChauffeur;
  DateTime? get arriveeChauffeur => _arriveeChauffeur;

  bool _chargementCarte = false;
  bool get chargementCarte => _chargementCarte;

  String? _erreur;
  String? get erreur => _erreur;

  void _surDemandes(List<Demande> liste) {
    _demandes = liste
        .where((d) =>
            d.statut == StatutDemande.active ||
            d.statut == StatutDemande.jumelee)
        .toList();
    _chargementDemandes = false;
    // La demande choisie a pu changer de statut (acceptée) : on la rafraîchit.
    final id = _demandeChoisie?.id;
    if (id != null) {
      for (final d in _demandes) {
        if (d.id == id) {
          _demandeChoisie = d;
          break;
        }
      }
    }
    notifyListeners();
  }

  void _surTrajets(List<Trajet> liste) {
    _trajets = liste;
    // Si une acceptation vient d'arriver pour la demande choisie, on met la
    // carte à jour sans que l'utilisateur ait à refaire son choix.
    final avant = _chauffeur?.id;
    final apres = _trouverChauffeur()?.id;
    if (avant != apres && _demandeChoisie != null) {
      _calculerSuivi();
    }
    notifyListeners();
  }

  void _surErreur(Object _) {
    _chargementDemandes = false;
    _erreur = 'Impossible de charger les données.';
    notifyListeners();
  }

  /// Le trajet (s'il existe) dont la liste des passagers acceptés contient la
  /// demande choisie.
  Trajet? _trouverChauffeur() {
    final d = _demandeChoisie;
    if (d == null) return null;
    for (final t in _trajets) {
      for (final p in t.passagersAcceptes) {
        if (p.demandeId == d.id) return t;
      }
    }
    return null;
  }

  /// Choisit une demande : trace sa route, puis cherche un chauffeur accepté.
  Future<void> choisirDemande(Demande demande) async {
    _demandeChoisie = demande;
    _traceMoi = const [];
    _chauffeur = null;
    _traceChauffeur = const [];
    _arriveeChauffeur = null;
    _chargementCarte = true;
    _erreur = null;
    notifyListeners();
    final id = ++_calcul;
    try {
      final trace = _versLatLng(
        await _itineraire.traceRoute([demande.depart, demande.arrivee]),
      );
      if (_ferme || id != _calcul) return;
      _traceMoi = trace;
    } catch (e) {
      if (_ferme || id != _calcul) return;
      debugPrint('Carte passager : $e');
      _erreur = 'Impossible de tracer ta route.';
    }
    if (_ferme || id != _calcul) return;
    _chargementCarte = false;
    notifyListeners();
    await _calculerSuivi();
  }

  /// Si un chauffeur a accepté, calcule son itinéraire et son heure estimée
  /// au point de ramassage.
  Future<void> _calculerSuivi() async {
    final d = _demandeChoisie;
    final t = _trouverChauffeur();
    _chauffeur = t;
    _traceChauffeur = const [];
    _arriveeChauffeur = null;
    notifyListeners();
    if (d == null || t == null) return;
    final id = ++_calculSuivi;
    try {
      final trace = _versLatLng(await _itineraire.traceRoute(t.pointsItineraire));
      final durees = await _itineraire.dureesSegments([t.depart, d.depart]);
      if (_ferme || id != _calculSuivi) return;
      _traceChauffeur = trace;
      final sec = durees.fold<int>(0, (s, v) => s + v);
      _arriveeChauffeur = t.dateHeure.add(Duration(seconds: sec));
    } catch (e) {
      if (_ferme || id != _calculSuivi) return;
      debugPrint('Suivi chauffeur : $e');
    }
    if (_ferme || id != _calculSuivi) return;
    notifyListeners();
  }

  List<LatLng> _versLatLng(List<({double lat, double lng})> pts) =>
      [for (final p in pts) LatLng(p.lat, p.lng)];

  @override
  void dispose() {
    _ferme = true;
    _abonnementDemandes.cancel();
    _abonnementTrajets.cancel();
    super.dispose();
  }
}
