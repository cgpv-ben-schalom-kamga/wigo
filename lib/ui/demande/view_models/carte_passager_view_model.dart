import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/suivi_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../data/services/identite_service.dart';
import '../../../data/services/localisation_service.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../../domain/services/regle_confirmation.dart';
import '../../../domain/services/regle_demande.dart';
import '../../../domain/services/regle_suivi.dart';

/// État de la carte du passager pour la demande choisie.
///
/// Affiche la route du passager, puis l'heure d'arrivée du chauffeur qui l'a
/// accepté. Le point du chauffeur suit les règles de [RegleSuivi].
class CartePassagerViewModel extends ChangeNotifier {
  CartePassagerViewModel({
    required DemandeRepository demandeRepository,
    required TrajetRepository trajetRepository,
    required this._itineraire,
    required this._suiviRepository,
    required this._localisation,
    required IdentiteService identite,
  }) : _trajetRepository = trajetRepository,
       _demandeRepository = demandeRepository {
    identite.idAppareil().then((id) {
      if (_ferme) return;
      _monId = id;
      notifyListeners();
    });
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
  final LocalisationService _localisation;
  final DemandeRepository _demandeRepository;

  /// Identifiant de l'appareil, ou null tant qu'il n'est pas lu.
  String? _monId;

  late final StreamSubscription<List<Demande>> _abonnementDemandes;
  late final StreamSubscription<List<Trajet>> _abonnementTrajets;

  /// Abonnement à la position du chauffeur accepté.
  StreamSubscription<PositionChauffeur?>? _abonnementPosition;

  /// Dernière position reçue du chauffeur.
  PositionChauffeur? _positionLive;

  /// Lien de suivi créé pour la demande choisie, ou null.
  String? _lienSuivi;
  String? get lienSuivi => _lienSuivi;

  /// Indique si le lien de suivi est en cours de création.
  bool _creationLien = false;
  bool get creationLien => _creationLien;

  /// Indique si le view model a été libéré.
  bool _ferme = false;

  /// Numéros des derniers calculs, pour ignorer un résultat périmé.
  int _calcul = 0;
  int _calculSuivi = 0;

  List<Demande> _demandes = const [];

  /// Demandes actives ou déjà acceptées par un chauffeur.
  List<Demande> get demandes => _demandes;

  /// Trajets publiés, pour retrouver celui qui a accepté la demande.
  List<Trajet> _trajets = const [];

  /// Indique si les demandes sont en cours de chargement.
  bool _chargementDemandes = true;
  bool get chargementDemandes => _chargementDemandes;

  /// Demande affichée sur la carte.
  Demande? _demandeChoisie;
  Demande? get demandeChoisie => _demandeChoisie;

  /// Tracé de la route du passager.
  List<LatLng> _traceMoi = const [];
  List<LatLng> get traceMoi => _traceMoi;

  /// Trajet du chauffeur qui a accepté la demande choisie.
  Trajet? _chauffeur;
  Trajet? get chauffeur => _chauffeur;

  /// Étape actuelle du suivi.
  PhaseSuivi _phase = PhaseSuivi.attente;
  PhaseSuivi get phase => _phase;

  /// Dernières mesures entre le chauffeur et le ramassage ou la dépose.
  int? _minutesAuRamassage;
  double? _distanceDeposeM;

  /// Heure du dernier calcul d'arrivée en direct, limité à un par 30 s.
  DateTime? _dernierCalculEta;

  /// Calculateur de distances entre deux points.
  static final _distance = Distance();

  /// Position du chauffeur à afficher, ou null si elle reste cachée.
  LatLng? get positionChauffeur {
    final live = _positionLive;
    if (live == null || !RegleSuivi.pointVisible(_phase)) return null;
    return LatLng(live.lat, live.lng);
  }

  /// Indique si le point du chauffeur est affiché.
  bool get suiviEnDirect => positionChauffeur != null;

  /// Heure estimée d'arrivée du chauffeur au ramassage.
  DateTime? _arriveeChauffeur;
  DateTime? get arriveeChauffeur => _arriveeChauffeur;

  /// Indique si la route est en cours de calcul.
  bool _chargementCarte = false;
  bool get chargementCarte => _chargementCarte;

  /// Message d'erreur à afficher, ou null.
  String? _erreur;
  String? get erreur => _erreur;

  /// Met à jour les demandes et la demande choisie.
  void _surDemandes(List<Demande> liste) {
    _demandes = liste
        .where((d) =>
            d.statut == StatutDemande.active ||
            d.statut == StatutDemande.jumelee)
        .toList();
    _chargementDemandes = false;
    final id = _demandeChoisie?.id;
    if (id != null) {
      final trouvee = _demandes.where((d) => d.id == id);
      if (trouvee.isEmpty) {
        // La demande choisie a été supprimée ou nettoyée.
        _oublierDemande();
      } else {
        _demandeChoisie = trouvee.first;
      }
    }
    notifyListeners();
  }

  /// Met à jour les trajets et relance le suivi si le chauffeur change.
  void _surTrajets(List<Trajet> liste) {
    _trajets = liste;
    final avant = _chauffeur?.id;
    final nouveau = _trouverChauffeur();
    if (avant != nouveau?.id && _demandeChoisie != null) {
      _calculerSuivi();
    } else if (nouveau != null) {
      _chauffeur = nouveau;
      _majPhase();
    }
    notifyListeners();
  }

  /// Affiche une erreur de lecture des données.
  void _surErreur(Object _) {
    _chargementDemandes = false;
    _erreur = 'Impossible de charger les données.';
    notifyListeners();
  }

  /// Trajet qui a accepté la demande choisie, ou null.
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

  /// Retire la demande choisie et tout ce qui en dépend.
  void _oublierDemande() {
    ++_calcul;
    _demandeChoisie = null;
    _traceMoi = const [];
    _lienSuivi = null;
    _chauffeur = null;
    _arriveeChauffeur = null;
    _phase = PhaseSuivi.attente;
    _ecouterPosition(null);
  }

  /// Indique si la demande choisie a été publiée depuis cet appareil et peut
  /// être supprimée.
  bool get peutSupprimer {
    final d = _demandeChoisie;
    return d != null &&
        _monId != null &&
        d.appareilId == _monId &&
        RegleDemande.supprimable(d);
  }

  /// Supprime la demande choisie et retourne un message d'erreur, ou null.
  Future<String?> supprimerDemande() async {
    final d = _demandeChoisie;
    if (d == null || !peutSupprimer) {
      return 'Cette demande ne peut pas être supprimée.';
    }
    try {
      await _demandeRepository
          .supprimerDemande(d.id)
          .timeout(const Duration(seconds: 10));
      if (!_ferme) {
        _oublierDemande();
        notifyListeners();
      }
      return null;
    } catch (e) {
      debugPrint('Suppression demande : $e');
      return 'Impossible de supprimer la demande. Réessaie.';
    }
  }

  /// Affiche [demande] et son éventuel chauffeur.
  Future<void> choisirDemande(Demande demande) async {
    _demandeChoisie = demande;
    _traceMoi = const [];
    _lienSuivi = null;
    _chauffeur = null;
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

  /// Écoute le chauffeur accepté et calcule son heure prévue au ramassage.
  Future<void> _calculerSuivi() async {
    final d = _demandeChoisie;
    final t = _trouverChauffeur();
    _chauffeur = t;
    _arriveeChauffeur = null;
    _phase = PhaseSuivi.attente;
    _minutesAuRamassage = null;
    _distanceDeposeM = null;
    _dernierCalculEta = null;
    _ecouterPosition(t?.id);
    _majPhase();
    notifyListeners();
    if (d == null || t == null) return;
    final id = ++_calculSuivi;
    try {
      // Départ du chauffeur + durée jusqu'au ramassage, en passant par les
      // passagers acceptés avant.
      final durees = await _itineraire.dureesSegments(
        _pointsJusquAuRamassage(t, d),
      );
      if (_ferme || id != _calculSuivi) return;
      final sec = durees.fold<int>(0, (s, v) => s + v);
      // On n'écrase pas une heure déjà calculée en direct.
      _arriveeChauffeur ??= t.dateHeure.add(Duration(seconds: sec));
    } catch (e) {
      if (_ferme || id != _calculSuivi) return;
      debugPrint('Suivi chauffeur : $e');
    }
    if (_ferme || id != _calculSuivi) return;
    notifyListeners();
  }

  /// Remplace l'écoute de position par celle du trajet [trajetId].
  void _ecouterPosition(String? trajetId) {
    _abonnementPosition?.cancel();
    _abonnementPosition = null;
    _positionLive = null;
    if (trajetId == null) return;
    _abonnementPosition = _trajetRepository.position(trajetId).listen((p) {
      if (_ferme) return;
      _positionLive = p;
      _surNouvellePosition();
      notifyListeners();
    });
  }

  /// Arrêts du chauffeur depuis son départ jusqu'au ramassage de [d].
  List<Lieu> _pointsJusquAuRamassage(Trajet t, Demande d) {
    final cle = Trajet.cleRamassage(d.id);
    final i = t.arrets.indexWhere((a) => a.cle == cle);
    if (i < 0) return [t.depart, d.depart];
    // pointsItineraire commence par le départ : l'arrêt i y est à l'indice
    // i + 1.
    return t.pointsItineraire.sublist(0, i + 2);
  }

  /// Met à jour les mesures et la phase après une position du chauffeur.
  void _surNouvellePosition() {
    final p = _positionLive;
    final d = _demandeChoisie;
    if (p == null || d == null) return;
    final ici = LatLng(p.lat, p.lng);
    _distanceDeposeM = _distance.as(
      LengthUnit.Meter,
      ici,
      LatLng(d.arrivee.lat, d.arrivee.lng),
    );
    _majPhase();
    _rafraichirArrivee(ici);
  }

  /// Recalcule l'heure d'arrivée au ramassage depuis [ici].
  Future<void> _rafraichirArrivee(LatLng ici) async {
    final d = _demandeChoisie;
    if (d == null || _phase.index >= PhaseSuivi.aBord.index) return;
    final maintenant = DateTime.now();
    final dernier = _dernierCalculEta;
    if (dernier != null &&
        maintenant.difference(dernier) < const Duration(seconds: 30)) {
      return;
    }
    _dernierCalculEta = maintenant;
    final t = _chauffeur;
    if (t == null) return;
    try {
      final durees = await _itineraire.dureesSegments([
        Lieu(libelle: 'chauffeur', lat: ici.latitude, lng: ici.longitude),
        ..._arretsRestants(t, d),
        d.depart,
      ]);
      if (_ferme) return;
      final sec = durees.fold<int>(0, (s, v) => s + v);
      _minutesAuRamassage = (sec / 60).round();
      _arriveeChauffeur = DateTime.now().add(Duration(seconds: sec));
      _majPhase();
      notifyListeners();
    } catch (e) {
      debugPrint('Heure d\'arrivée : $e');
    }
  }

  /// Arrêts qui restent au chauffeur avant le ramassage de [d].
  List<Lieu> _arretsRestants(Trajet t, Demande d) {
    final cle = Trajet.cleRamassage(d.id);
    final arrets = <Lieu>[];
    for (final a in t.arrets) {
      if (a.cle == cle) break;
      final p = a.passager;
      if (a.ramassage && p.etat == EtatPassager.enAttente) {
        arrets.add(p.depart);
      } else if (!a.ramassage && p.etat != EtatPassager.depose) {
        arrets.add(p.arrivee);
      }
    }
    return arrets;
  }

  /// État du passager choisi sur le trajet [t].
  EtatPassager _etatPassager(Trajet t) {
    final id = _demandeChoisie?.id;
    for (final p in t.passagersAcceptes) {
      if (p.demandeId == id) return p.etat;
    }
    return EtatPassager.enAttente;
  }

  /// Fait avancer la phase du suivi selon [RegleSuivi].
  void _majPhase() {
    final t = _chauffeur;
    if (t == null) {
      _phase = PhaseSuivi.attente;
      return;
    }
    _phase = RegleSuivi.suivante(
      actuelle: _phase,
      statut: t.statut,
      etat: _etatPassager(t),
      minutesAuRamassage: _minutesAuRamassage,
      distanceDeposeM: _distanceDeposeM,
    );
  }

  /// État du passager choisi, ou null sans chauffeur.
  EtatPassager? get etatPassager {
    final t = _chauffeur;
    return t == null ? null : _etatPassager(t);
  }

  /// Indique si une confirmation est en cours.
  bool _confirmation = false;
  bool get confirmation => _confirmation;

  /// Confirme l'étape suivante du passager et retourne le message à afficher.
  ///
  /// Refusée si le passager est trop loin du chauffeur
  /// ([RegleConfirmation.confirmationPassagerM]).
  Future<String> confirmerEtape() async {
    final t = _chauffeur;
    final d = _demandeChoisie;
    final live = _positionLive;
    if (t == null || d == null || !t.enCours) {
      return 'Le trajet n\'a pas encore démarré.';
    }
    final actuel = _etatPassager(t);
    final suivant = RegleConfirmation.suivant(actuel);
    if (suivant == null) return 'Tu es déjà arrivé.';
    if (live == null) return 'Position du chauffeur inconnue. Réessaie.';
    _confirmation = true;
    notifyListeners();
    try {
      final moi = await _localisation.positionActuelle();
      final distance = _distance.as(
        LengthUnit.Meter,
        LatLng(moi.lat, moi.lng),
        LatLng(live.lat, live.lng),
      );
      if (!RegleConfirmation.confirmationPassagerValide(distance)) {
        return 'Tu dois être avec le chauffeur pour confirmer '
            '(il est à ${distance.round()} m).';
      }
      await _trajetRepository.majEtatPassager(t, d.id, suivant);
      return suivant == EtatPassager.aBord
          ? 'Bon trajet !'
          : 'Arrivée confirmée. Merci d\'avoir voyagé avec Wigo.';
    } catch (e) {
      debugPrint('Confirmation : $e');
      return 'Impossible de confirmer (localisation refusée ?).';
    } finally {
      _confirmation = false;
      if (!_ferme) notifyListeners();
    }
  }

  /// Lien de suivi de la demande choisie, créé au premier appel.
  ///
  /// Le lien ne couvre que le tronçon du passager.
  Future<String?> creerLienSuivi() async {
    final d = _demandeChoisie;
    final t = _chauffeur;
    if (d == null || t == null) return null;
    if (_lienSuivi != null) return _lienSuivi;
    _creationLien = true;
    notifyListeners();
    try {
      // Réutilise la route déjà calculée si elle existe.
      final trace = _traceMoi.isNotEmpty
          ? [for (final p in _traceMoi) (lat: p.latitude, lng: p.longitude)]
          : await _itineraire.traceRoute([d.depart, d.arrivee]);
      _lienSuivi = await _suiviRepository.creer(
        demandeId: d.id,
        trajetId: t.id,
        ramassage: d.depart,
        depose: d.arrivee,
        trace: trace,
        // TODO: utiliser le profil du chauffeur quand il existera.
        chauffeurPrenom: 'Chauffeur Wigo',
        chauffeurVehicule: 'Véhicule non renseigné',
        etat: _etatPassager(t),
      );
    } catch (e) {
      debugPrint('Lien suivi : $e');
      _erreur = 'Impossible de créer le lien de suivi.';
    }
    _creationLien = false;
    notifyListeners();
    return _lienSuivi;
  }

  /// Convertit les points du service en [LatLng] pour la carte.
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
