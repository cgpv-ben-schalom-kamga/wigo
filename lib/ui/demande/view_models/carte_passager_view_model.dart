import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/suivi_repository.dart';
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
    required this._suiviRepository,
  }) : _trajetRepository = trajetRepository {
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
  final SuiviRepository _suiviRepository;
  final TrajetRepository _trajetRepository;
  late final StreamSubscription<List<Demande>> _abonnementDemandes;
  late final StreamSubscription<List<Trajet>> _abonnementTrajets;

  /// Écoute de la position publique du chauffeur accepté (null sinon).
  StreamSubscription<PositionChauffeur?>? _abonnementPosition;
  PositionChauffeur? _positionLive;

  /// Lien de suivi déjà créé pour la demande choisie (null tant qu'aucun).
  String? _lienSuivi;
  String? get lienSuivi => _lienSuivi;

  bool _creationLien = false;
  bool get creationLien => _creationLien;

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

  /// Position affichée du chauffeur : sa position GPS en direct dès qu'il a
  /// démarré le trajet ; avant, son point de départ.
  LatLng? get positionChauffeur {
    final live = _positionLive;
    if (live != null) return LatLng(live.lat, live.lng);
    final t = _chauffeur;
    return t == null ? null : LatLng(t.depart.lat, t.depart.lng);
  }

  /// Vrai quand le chauffeur a démarré et publie sa position.
  bool get suiviEnDirect => _positionLive != null && (_chauffeur?.enCours ?? false);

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
    final nouveau = _trouverChauffeur();
    if (avant != nouveau?.id && _demandeChoisie != null) {
      _calculerSuivi();
    } else if (nouveau != null) {
      // Même chauffeur : on garde sa version la plus récente (statut en
      // cours / terminé, places, etc.).
      _chauffeur = nouveau;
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
    _lienSuivi = null;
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
    _ecouterPosition(t?.id);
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

  /// (Ré)abonne l'écoute de la position publique du chauffeur [trajetId].
  void _ecouterPosition(String? trajetId) {
    _abonnementPosition?.cancel();
    _abonnementPosition = null;
    _positionLive = null;
    if (trajetId == null) return;
    _abonnementPosition = _trajetRepository.position(trajetId).listen((p) {
      if (_ferme) return;
      _positionLive = p;
      notifyListeners();
    });
  }

  /// Crée (une seule fois par demande) le lien de suivi à partager à un tiers
  /// et le retourne. Le lien ne couvre que le tronçon ramassage → dépose du
  /// passager ; il devient actif quand le chauffeur démarre et expire 15 min
  /// après la fin du trajet (logique côté page publique).
  Future<String?> creerLienSuivi() async {
    final d = _demandeChoisie;
    final t = _chauffeur;
    if (d == null || t == null) return null;
    if (_lienSuivi != null) return _lienSuivi;
    _creationLien = true;
    notifyListeners();
    try {
      // Tracé du tronçon : réutilise la route déjà calculée si elle existe.
      final trace = _traceMoi.isNotEmpty
          ? [for (final p in _traceMoi) (lat: p.latitude, lng: p.longitude)]
          : await _itineraire.traceRoute([d.depart, d.arrivee]);
      _lienSuivi = await _suiviRepository.creer(
        demandeId: d.id,
        trajetId: t.id,
        ramassage: d.depart,
        depose: d.arrivee,
        trace: trace,
        // Pas encore de profil chauffeur au modèle : valeurs publiques neutres.
        chauffeurPrenom: 'Chauffeur Wigo',
        chauffeurVehicule: 'Véhicule non renseigné',
      );
    } catch (e) {
      debugPrint('Lien suivi : $e');
      _erreur = 'Impossible de créer le lien de suivi.';
    }
    _creationLien = false;
    notifyListeners();
    return _lienSuivi;
  }

  List<LatLng> _versLatLng(List<({double lat, double lng})> pts) =>
      [for (final p in pts) LatLng(p.lat, p.lng)];

  @override
  void dispose() {
    _ferme = true;
    _abonnementPosition?.cancel();
    _abonnementDemandes.cancel();
    _abonnementTrajets.cancel();
    super.dispose();
  }
}
