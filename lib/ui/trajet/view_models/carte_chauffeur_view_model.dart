import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../data/services/localisation_service.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../../domain/services/matching_service.dart';

/// Une correspondance enrichie du tracé de son itinéraire (route principale du
/// chauffeur + ce passager inséré), prête à dessiner sur la carte.
class CorrespondanceTracee {
  const CorrespondanceTracee({required this.correspondance, required this.trace});

  final Correspondance correspondance;
  final List<LatLng> trace;
}

/// Carte du chauffeur : pour un trajet choisi, calcule son itinéraire
/// principal (départ → ramassages/déposes des passagers acceptés → arrivée)
/// et les passagers encore compatibles à afficher sur la carte.
///
/// Accepter un passager recalcule l'itinéraire principal, met à jour les
/// places restantes et l'heure d'arrivée estimée, et persiste le tout.
class CarteChauffeurViewModel extends ChangeNotifier {
  CarteChauffeurViewModel({
    required TrajetRepository trajetRepository,
    required this._demandeRepository,
    required MatchingService matchingService,
    required this._itineraire,
    required this._localisation,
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
  late final StreamSubscription<List<Trajet>> _abonnement;

  /// Abonnement au GPS pendant un trajet en cours (null sinon).
  StreamSubscription<({double lat, double lng})>? _gps;

  /// Vrai quand la position est publiée en direct.
  bool get suiviActif => _gps != null;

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

  /// Passagers déjà acceptés sur le trajet choisi.
  List<PassagerAccepte> get passagersAcceptes =>
      _trajetChoisi?.passagersAcceptes ?? const [];

  /// Tracé de l'itinéraire principal du chauffeur (via les passagers acceptés).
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

  /// Vrai pendant qu'une acceptation est en cours (persistance + recalcul).
  bool _enTraitement = false;
  bool get enTraitement => _enTraitement;

  String? _erreur;
  String? get erreur => _erreur;

  void _surTrajets(List<Trajet> liste) {
    _trajets = liste;
    _chargementTrajets = false;
    // Si le trajet choisi a été rafraîchi par la bd, on garde la version la
    // plus récente sans relancer un calcul (le calcul suit l'acceptation).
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

  /// Calcule l'itinéraire principal du trajet et les passagers compatibles.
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

  /// Accepte le passager de [correspondance] : persiste, puis recalcule
  /// l'itinéraire principal, les places et l'heure d'arrivée.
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
      // Recalcule route principale, ETA et liste compatible (places à jour).
      await choisirTrajet(maj);
    } catch (e) {
      if (_ferme) return;
      debugPrint('Acceptation : $e');
      _enTraitement = false;
      _erreur = 'Impossible d\'accepter ce passager.';
      notifyListeners();
    }
  }

  /// Démarre le trajet choisi : statut « en cours » en bd, puis publication
  /// de la position GPS à chaque déplacement. Appuyer sur Démarrer est le
  /// consentement du chauffeur au suivi (cahier) ; c'est aussi à partir de là
  /// que le lien partagé par un passager devient actif.
  Future<void> demarrerTrajet() async {
    final trajet = _trajetChoisi;
    if (trajet == null || trajet.enCours || _enTraitement) return;
    _enTraitement = true;
    _erreur = null;
    notifyListeners();
    try {
      // Une première lecture vérifie la permission AVANT d'écrire le statut :
      // si elle est refusée, le trajet ne passe pas « en cours » sans suivi.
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
    } catch (e) {
      debugPrint('Démarrer : $e');
      _erreur = 'Impossible de démarrer le suivi (localisation refusée ?).';
    }
    _enTraitement = false;
    notifyListeners();
  }

  /// Termine le trajet : coupe le GPS, statut « terminé » + heure de fin.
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

  /// Points du tracé « aperçu » d'un candidat : itinéraire principal actuel
  /// avec le candidat inséré juste avant l'arrivée.
  List<Lieu> _pointsAvecCandidat(Trajet trajet, Correspondance c) => [
    trajet.depart,
    for (final p in trajet.passagersAcceptes) ...[p.depart, p.arrivee],
    c.demande.depart,
    c.demande.arrivee,
    trajet.arrivee,
  ];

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
