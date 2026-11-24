import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../data/services/localisation_service.dart';
import '../../../data/services/navigation_service.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../../domain/services/lien_navigation.dart';
import '../../../domain/services/matching_service.dart';

/// Passager compatible avec le tracé de l'itinéraire si on l'ajoute.
class CorrespondanceTracee {
  const CorrespondanceTracee({required this.correspondance, required this.trace});

  final Correspondance correspondance;
  final List<LatLng> trace;
}

/// Carte du chauffeur : pour le trajet choisi, calcule l'itinéraire
/// principal (via les passagers acceptés), l'heure d'arrivée et les
/// passagers encore compatibles. Gère aussi l'acceptation et le suivi
/// (Démarrer / Terminer).
class CarteChauffeurViewModel extends ChangeNotifier {
  CarteChauffeurViewModel({
    required TrajetRepository trajetRepository,
    required this._demandeRepository,
    required MatchingService matchingService,
    required this._itineraire,
    required this._localisation,
    required this._navigation,
  })  : _trajetRepository = trajetRepository,
        _matching = matchingService {
    _abonnement = trajetRepository.trajets().listen(
      _surTrajets,
      onError: _surErreurTrajets,
    );
  }

  final TrajetRepository _trajetRepository;
  final DemandeRepository _demandeRepository;
  final MatchingService _matching;
  final CalculItineraire _itineraire;
  final LocalisationService _localisation;
  final NavigationService _navigation;
  late final StreamSubscription<List<Trajet>> _abonnement;

  /// Abonnement au GPS pendant un trajet en cours (null sinon).
  StreamSubscription<({double lat, double lng})>? _gps;

  /// Vrai quand la position est publiée en direct.
  bool get suiviActif => _gps != null;

  /// Vrai une fois l'écran fermé.
  bool _ferme = false;

  /// Numéro du dernier calcul (un résultat plus ancien est ignoré).
  int _calcul = 0;

  List<Trajet> _trajets = const [];
  List<Trajet> get trajets => _trajets;

  bool _chargementTrajets = true;
  bool get chargementTrajets => _chargementTrajets;

  Trajet? _trajetChoisi;
  Trajet? get trajetChoisi => _trajetChoisi;

  /// Passagers déjà acceptés sur le trajet choisi.
  List<PassagerAccepte> get passagersAcceptes =>
      _trajetChoisi?.passagersAcceptes ?? const [];

  /// Tracé de l'itinéraire principal.
  List<LatLng> _routeBase = const [];
  List<LatLng> get routeBase => _routeBase;

  /// Durée totale estimée de l'itinéraire principal, en secondes.
  int _dureeTotaleSec = 0;
  int get dureeTotaleSec => _dureeTotaleSec;

  /// Heure d'arrivée estimée (départ + durée totale), null tant qu'inconnue.
  DateTime? _arriveeEstimee;
  DateTime? get arriveeEstimee => _arriveeEstimee;

  List<CorrespondanceTracee> _correspondances = const [];
  List<CorrespondanceTracee> get correspondances => _correspondances;

  String? _demandeSelectionnee;
  String? get demandeSelectionnee => _demandeSelectionnee;

  bool _chargementCarte = false;
  bool get chargementCarte => _chargementCarte;

  /// Vrai pendant une action (accepter, démarrer, terminer).
  bool _enTraitement = false;
  bool get enTraitement => _enTraitement;

  String? _erreur;
  String? get erreur => _erreur;

  /// Nouvelle liste de trajets reçue de la base.
  void _surTrajets(List<Trajet> liste) {
    _trajets = liste;
    _chargementTrajets = false;
    // Le trajet choisi n'est pas recalculé ici (il l'est après une action).
    notifyListeners();
  }

  /// Erreur de lecture des trajets.
  void _surErreurTrajets(Object _) {
    _chargementTrajets = false;
    _erreur = 'Impossible de charger les trajets.';
    notifyListeners();
  }

  /// Sélectionne (ou désélectionne) un passager sur la carte.
  void selectionnerDemande(String? id) {
    _demandeSelectionnee = id;
    notifyListeners();
  }

  /// Choisit un trajet : calcule son itinéraire principal, l'heure d'arrivée
  /// et les passagers compatibles (avec leur tracé).
  Future<void> choisirTrajet(Trajet trajet) async {
    if (_trajetChoisi?.id != trajet.id) {
      await _gps?.cancel();
      _gps = null;
    }
    _trajetChoisi = trajet;
    _demandeSelectionnee = null;
    _routeBase = const [];
    _correspondances = const [];
    _dureeTotaleSec = 0;
    _arriveeEstimee = null;
    _chargementCarte = true;
    _erreur = null;
    notifyListeners();
    final id = ++_calcul;
    try {
      final points = trajet.pointsItineraire;
      final demandes = await _demandeRepository.demandes().first;
      final corr = await _matching.pourTrajet(trajet, demandes);

      final durees = await _itineraire.dureesSegments(points);
      final totalSec = durees.fold<int>(0, (s, v) => s + v);
      final base = _versLatLng(await _itineraire.traceRoute(points));

      final tracees = <CorrespondanceTracee>[];
      for (final c in corr) {
        final trace = _versLatLng(
          await _itineraire.traceRoute(_pointsAvecCandidat(trajet, c)),
        );
        tracees.add(CorrespondanceTracee(correspondance: c, trace: trace));
      }
      if (_ferme || id != _calcul) return;
      _routeBase = base;
      _dureeTotaleSec = totalSec;
      _arriveeEstimee = trajet.dateHeure.add(Duration(seconds: totalSec));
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

  /// Accepte un passager : enregistre, puis recalcule l'itinéraire, les
  /// places et l'heure d'arrivée.
  Future<void> accepterDemande(Correspondance correspondance) async {
    final trajet = _trajetChoisi;
    if (trajet == null || _enTraitement) return;

    final passager = PassagerAccepte(
      demandeId: correspondance.demande.id,
      depart: correspondance.demande.depart,
      arrivee: correspondance.demande.arrivee,
      nbPersonnes: correspondance.demande.nbPersonnes,
    );

    _enTraitement = true;
    _erreur = null;
    notifyListeners();
    try {
      await _trajetRepository.accepterPassager(trajet, passager);
      await _demandeRepository.marquerJumelee(passager.demandeId);
      final maj = trajet.copyWith(
        placesDisponibles: trajet.placesDisponibles - passager.nbPersonnes,
        passagersAcceptes: [...trajet.passagersAcceptes, passager],
      );
      _enTraitement = false;
      // Recalcule l'itinéraire, l'heure d'arrivée et la liste (places à jour).
      await choisirTrajet(maj);
    } catch (e) {
      if (_ferme) return;
      debugPrint('Acceptation : $e');
      _enTraitement = false;
      _erreur = 'Impossible d\'accepter ce passager.';
      notifyListeners();
    }
  }

  /// Démarre le trajet : statut « en cours », puis envoi de la position GPS
  /// à chaque déplacement.
  /// Cahier : appuyer sur Démarrer vaut consentement au suivi ; le lien
  /// partagé par un passager devient actif à ce moment.
  Future<void> demarrerTrajet() async {
    final trajet = _trajetChoisi;
    if (trajet == null || trajet.enCours || _enTraitement) return;
    _enTraitement = true;
    _erreur = null;
    notifyListeners();
    try {
      // Lire la position d'abord vérifie la permission : si elle est refusée,
      // le trajet ne passe pas « en cours ».
      final premiere = await _localisation.positionActuelle();
      await _trajetRepository.demarrer(trajet);
      await _trajetRepository.publierPosition(
        trajet.id,
        premiere.lat,
        premiere.lng,
      );
      _trajetChoisi = trajet.copyWith(
        statut: StatutTrajet.enCours,
        debutLe: DateTime.now(),
      );
      _gps = _localisation.fluxPositions().listen(
        (p) => _trajetRepository.publierPosition(trajet.id, p.lat, p.lng),
        onError: (Object e) {
          debugPrint('GPS : $e');
          _erreur = 'Suivi GPS interrompu.';
          notifyListeners();
        },
      );
      // Le chauffeur conduit avec Google Maps ; le suivi continue dans Wigo.
      await ouvrirNavigation();
    } catch (e) {
      debugPrint('Démarrer : $e');
      _erreur = 'Impossible de démarrer le suivi (localisation refusée ?).';
    }
    _enTraitement = false;
    notifyListeners();
  }

  /// Ouvre Google Maps avec les arrêts restants du trajet choisi (ordre de
  /// Wigo), puis l'arrivée. Chauffeur seulement.
  Future<void> ouvrirNavigation() async {
    final t = _trajetChoisi;
    if (t == null) return;
    final ok = await _navigation.ouvrir(LienNavigation.googleMaps(t));
    if (_ferme) return;
    if (!ok) {
      _erreur = 'Impossible d\'ouvrir Google Maps.';
    } else if (LienNavigation.arretsRestants(t).length >
        LienNavigation.maxArrets) {
      _erreur = 'Google Maps n\'affiche que les '
          '${LienNavigation.maxArrets} premiers arrêts.';
    }
    notifyListeners();
  }

  /// Termine le trajet : coupe le GPS, statut « terminé » et heure de fin.
  Future<void> terminerTrajet() async {
    final trajet = _trajetChoisi;
    if (trajet == null || !trajet.enCours || _enTraitement) return;
    _enTraitement = true;
    notifyListeners();
    await _gps?.cancel();
    _gps = null;
    try {
      await _trajetRepository.terminer(trajet);
      _trajetChoisi = trajet.copyWith(
        statut: StatutTrajet.termine,
        finLe: DateTime.now(),
      );
    } catch (e) {
      debugPrint('Terminer : $e');
      _erreur = 'Impossible de terminer le trajet.';
    }
    _enTraitement = false;
    notifyListeners();
  }

  /// Le chauffeur confirme qu'un passager est à bord, puis déposé. C'est ce
  /// qui fait apparaître (puis disparaître) son point chez le passager et sur
  /// le lien partagé.
  Future<void> changerEtatPassager(
    PassagerAccepte passager,
    EtatPassager etat,
  ) async {
    final choisi = _trajetChoisi;
    if (choisi == null || _enTraitement) return;
    // Version la plus récente du trajet (elle connaît les liens de suivi
    // créés depuis par le passager).
    var trajet = choisi;
    for (final t in _trajets) {
      if (t.id == choisi.id) trajet = t;
    }
    _enTraitement = true;
    _erreur = null;
    notifyListeners();
    try {
      await _trajetRepository.majEtatPassager(trajet, passager.demandeId, etat);
      _trajetChoisi = choisi.copyWith(
        passagersAcceptes: [
          for (final p in choisi.passagersAcceptes)
            p.demandeId == passager.demandeId ? p.copyWith(etat: etat) : p,
        ],
      );
    } catch (e) {
      debugPrint('État passager : $e');
      _erreur = 'Impossible de mettre à jour le passager.';
    }
    _enTraitement = false;
    notifyListeners();
  }

  /// Arrêts de l'aperçu d'un candidat : itinéraire actuel avec le candidat
  /// ajouté avant l'arrivée.
  List<Lieu> _pointsAvecCandidat(Trajet trajet, Correspondance c) => [
    trajet.depart,
    for (final p in trajet.passagersAcceptes) ...[p.depart, p.arrivee],
    c.demande.depart,
    c.demande.arrivee,
    trajet.arrivee,
  ];

  /// Convertit les points du service en [LatLng] pour la carte.
  List<LatLng> _versLatLng(List<({double lat, double lng})> pts) =>
      [for (final p in pts) LatLng(p.lat, p.lng)];

  @override
  void dispose() {
    _ferme = true;
    _gps?.cancel();
    _abonnement.cancel();
    super.dispose();
  }
}
