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
import '../../../domain/services/ordre_arrets.dart';
import '../../../domain/services/regle_confirmation.dart';

/// Passager compatible, avec le tracé de l'itinéraire s'il est ajouté.
class CorrespondanceTracee {
  const CorrespondanceTracee({required this.correspondance, required this.trace});

  /// Passager compatible et ses mesures.
  final Correspondance correspondance;

  /// Tracé de l'itinéraire qui inclut ce passager.
  final List<LatLng> trace;
}

/// État de la carte du chauffeur pour le trajet choisi.
///
/// Gère l'itinéraire, les passagers compatibles, l'acceptation et le suivi du
/// trajet.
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

  /// Abonnement au GPS pendant un trajet en cours, ou null.
  StreamSubscription<({double lat, double lng})>? _gps;

  /// Dernière position du chauffeur et son heure de réception.
  ({double lat, double lng})? _maPosition;
  DateTime? _maPositionLe;

  /// Minuterie de détection des arrêts pendant le trajet, ou null.
  Timer? _verifArret;

  /// Calculateur de distances entre deux points.
  static final _distance = Distance();

  /// Indique si la position est publiée en direct.
  bool get suiviActif => _gps != null;

  /// Indique si le view model a été libéré.
  bool _ferme = false;

  /// Numéro du dernier calcul, pour ignorer un résultat périmé.
  int _calcul = 0;

  /// Trajets publiés.
  List<Trajet> _trajets = const [];
  List<Trajet> get trajets => _trajets;

  /// Indique si les trajets sont en cours de chargement.
  bool _chargementTrajets = true;
  bool get chargementTrajets => _chargementTrajets;

  /// Trajet affiché sur la carte.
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

  /// Heure d'arrivée estimée, ou null tant qu'elle est inconnue.
  DateTime? _arriveeEstimee;
  DateTime? get arriveeEstimee => _arriveeEstimee;

  /// Passagers encore compatibles avec le trajet choisi.
  List<CorrespondanceTracee> _correspondances = const [];
  List<CorrespondanceTracee> get correspondances => _correspondances;

  /// Identifiant de la demande sélectionnée sur la carte.
  String? _demandeSelectionnee;
  String? get demandeSelectionnee => _demandeSelectionnee;

  /// Indique si l'itinéraire est en cours de calcul.
  bool _chargementCarte = false;
  bool get chargementCarte => _chargementCarte;

  /// Indique si une action est en cours.
  bool _enTraitement = false;
  bool get enTraitement => _enTraitement;

  /// Message d'erreur à afficher, ou null.
  String? _erreur;
  String? get erreur => _erreur;

  /// Met à jour les trajets et l'état des passagers du trajet choisi.
  void _surTrajets(List<Trajet> liste) {
    _trajets = liste;
    _chargementTrajets = false;
    // L'itinéraire n'est pas recalculé ici, mais l'état des passagers est
    // repris, car un passager peut confirmer lui-même.
    final choisi = _trajetChoisi;
    if (choisi != null) {
      for (final t in liste) {
        if (t.id == choisi.id) {
          _trajetChoisi = choisi.copyWith(passagersAcceptes: t.passagersAcceptes);
        }
      }
    }
    notifyListeners();
  }

  /// Affiche une erreur de lecture des trajets.
  void _surErreurTrajets(Object _) {
    _chargementTrajets = false;
    _erreur = 'Impossible de charger les trajets.';
    notifyListeners();
  }

  /// Sélectionne la demande [id] sur la carte, ou aucune si null.
  void selectionnerDemande(String? id) {
    _demandeSelectionnee = id;
    notifyListeners();
  }

  /// Affiche [trajet] avec son itinéraire et ses passagers compatibles.
  Future<void> choisirTrajet(Trajet trajet) async {
    if (_trajetChoisi?.id != trajet.id) {
      await _gps?.cancel();
      _gps = null;
      _verifArret?.cancel();
      _verifArret = null;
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
      debugPrint('Carte chauffeur : $e');
      _erreur = 'Impossible de calculer les itinéraires.';
    }
    if (_ferme || id != _calcul) return;
    _chargementCarte = false;
    notifyListeners();
  }

  /// Accepte le passager de [correspondance] et recalcule l'itinéraire.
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
      final avec = trajet.copyWith(
        placesDisponibles: trajet.placesDisponibles - passager.nbPersonnes,
        passagersAcceptes: [...trajet.passagersAcceptes, passager],
      );
      final ordre = await OrdreArrets(_itineraire).calculer(avec);
      await _trajetRepository.accepterPassager(
        trajet,
        passager,
        ordreArrets: ordre,
      );
      await _demandeRepository.marquerJumelee(passager.demandeId);
      final maj = avec.copyWith(ordreArrets: ordre);
      _enTraitement = false;
      await choisirTrajet(maj);
    } catch (e) {
      if (_ferme) return;
      debugPrint('Acceptation : $e');
      _enTraitement = false;
      _erreur = 'Impossible d\'accepter ce passager.';
      notifyListeners();
    }
  }

  /// Démarre le trajet choisi et publie la position du chauffeur.
  ///
  /// Cahier d'analyse : appuyer sur Démarrer vaut consentement au suivi.
  Future<void> demarrerTrajet() async {
    final trajet = _trajetChoisi;
    if (trajet == null || trajet.enCours || _enTraitement) return;
    _enTraitement = true;
    _erreur = null;
    notifyListeners();
    try {
      // Lire la position vérifie d'abord la permission ; si elle est
      // refusée, le trajet ne démarre pas.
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
      _maPosition = premiere;
      _maPositionLe = DateTime.now();
      _gps = _localisation.fluxPositions().listen(
        (p) {
          _maPosition = p;
          _maPositionLe = DateTime.now();
          _trajetRepository.publierPosition(trajet.id, p.lat, p.lng);
        },
        onError: (Object e) {
          debugPrint('GPS : $e');
          _erreur = 'Suivi GPS interrompu.';
          notifyListeners();
        },
      );
      _verifArret?.cancel();
      _verifArret = Timer.periodic(
        const Duration(seconds: 10),
        (_) => _verifierArrets(),
      );
      await ouvrirNavigation();
    } catch (e) {
      debugPrint('Démarrer : $e');
      _erreur = 'Impossible de démarrer le suivi (localisation refusée ?).';
    }
    _enTraitement = false;
    notifyListeners();
  }

  /// Fait avancer un passager quand le chauffeur est arrêté à son point.
  ///
  /// Voir [RegleConfirmation.arreteAuPoint] ; un seul passager par appel.
  Future<void> _verifierArrets() async {
    final t = _trajetChoisi;
    final ici = _maPosition;
    final depuis = _maPositionLe;
    if (t == null || !t.enCours || ici == null || depuis == null) return;
    if (_enTraitement) return;
    for (final p in t.passagersAcceptes) {
      final suivant = RegleConfirmation.suivant(p.etat);
      if (suivant == null) continue;
      final cible = p.etat == EtatPassager.enAttente ? p.depart : p.arrivee;
      final distance = _distance.as(
        LengthUnit.Meter,
        LatLng(ici.lat, ici.lng),
        LatLng(cible.lat, cible.lng),
      );
      if (RegleConfirmation.arreteAuPoint(
        distanceAuPointM: distance,
        derniereMaj: depuis,
        maintenant: DateTime.now(),
      )) {
        await changerEtatPassager(p, suivant);
        return;
      }
    }
  }

  /// Ouvre Google Maps avec les arrêts restants du trajet choisi.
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

  /// Termine le trajet choisi et arrête le suivi GPS.
  Future<void> terminerTrajet() async {
    final trajet = _trajetChoisi;
    if (trajet == null || !trajet.enCours || _enTraitement) return;
    _enTraitement = true;
    notifyListeners();
    await _gps?.cancel();
    _gps = null;
    _verifArret?.cancel();
    _verifArret = null;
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

  /// Change l'état d'un passager à la demande du chauffeur.
  Future<void> changerEtatPassager(
    PassagerAccepte passager,
    EtatPassager etat,
  ) async {
    final choisi = _trajetChoisi;
    if (choisi == null || _enTraitement) return;
    // La version la plus récente connaît les liens de suivi créés depuis.
    var trajet = choisi;
    for (final t in _trajets) {
      if (t.id == choisi.id) trajet = t;
    }
    // Un état déjà confirmé ne recule jamais.
    for (final p in trajet.passagersAcceptes) {
      if (p.demandeId == passager.demandeId &&
          !RegleConfirmation.avance(p.etat, etat)) {
        return;
      }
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

  /// Points de [trajet] avec le passager de [c] ajouté avant l'arrivée.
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
    _verifArret?.cancel();
    _abonnement.cancel();
    super.dispose();
  }
}
