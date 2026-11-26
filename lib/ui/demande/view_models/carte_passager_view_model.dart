import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/suivi_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../data/services/localisation_service.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../../domain/services/regle_confirmation.dart';
import '../../../domain/services/regle_suivi.dart';

/// Carte du passager : pour la demande choisie, affiche sa propre route.
/// Quand un chauffeur accepte, son heure d'arrivée au ramassage s'affiche ;
/// son point n'apparaît qu'en approche puis sur le tronçon du passager
class CartePassagerViewModel extends ChangeNotifier {
  CartePassagerViewModel({
    required DemandeRepository demandeRepository,
    required TrajetRepository trajetRepository,
    required this._itineraire,
    required this._suiviRepository,
    required this._localisation,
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
  final LocalisationService _localisation;
  late final StreamSubscription<List<Demande>> _abonnementDemandes;
  late final StreamSubscription<List<Trajet>> _abonnementTrajets;

  /// Écoute de la position publique du chauffeur accepté.
  StreamSubscription<PositionChauffeur?>? _abonnementPosition;
  /// Dernière position GPS reçue du chauffeur.
  PositionChauffeur? _positionLive;

  /// Lien de suivi déjà créé pour la demande choisie.
  String? _lienSuivi;
  String? get lienSuivi => _lienSuivi;

  /// Vrai pendant la création du lien.
  bool _creationLien = false;
  bool get creationLien => _creationLien;

  /// Vrai une fois l'écran fermé.
  bool _ferme = false;

  /// Numéros des derniers calculs (route du passager, suivi du chauffeur) :
  /// un résultat plus ancien est ignoré.
  int _calcul = 0;
  int _calculSuivi = 0;

  List<Demande> _demandes = const [];

  /// Demandes du passager encore pertinentes (actives ou déjà jumelées).
  List<Demande> get demandes => _demandes;

  /// Tous les trajets, pour retrouver celui qui a accepté la demande.
  List<Trajet> _trajets = const [];

  bool _chargementDemandes = true;
  bool get chargementDemandes => _chargementDemandes;

  Demande? _demandeChoisie;
  Demande? get demandeChoisie => _demandeChoisie;

  /// Tracé de la route du passager (départ vers arrivée).
  List<LatLng> _traceMoi = const [];
  List<LatLng> get traceMoi => _traceMoi;

  /// Trajet du chauffeur qui a accepté la demande choisie.
  Trajet? _chauffeur;
  Trajet? get chauffeur => _chauffeur;

  /// Étape du suivi (attente, en route, approche, à bord, déposé, terminé).
  PhaseSuivi _phase = PhaseSuivi.attente;
  PhaseSuivi get phase => _phase;

  /// Dernières mesures entre le chauffeur et les points du passager.
  int? _minutesAuRamassage;
  double? _distanceDeposeM;

  /// Heure du dernier calcul d'arrivée en direct (limité à un toutes les 30 s).
  DateTime? _dernierCalculEta;

  /// Calcul des distances en mètres.
  static final _distance = Distance();

  /// Position du chauffeur à afficher, ou null si elle doit rester cachée.
  LatLng? get positionChauffeur {
    final live = _positionLive;
    if (live == null || !RegleSuivi.pointVisible(_phase)) return null;
    return LatLng(live.lat, live.lng);
  }

  /// Vrai quand le point du chauffeur est affiché.
  bool get suiviEnDirect => positionChauffeur != null;

  /// Heure estimée d'arrivée du chauffeur au point de ramassage.
  DateTime? _arriveeChauffeur;
  DateTime? get arriveeChauffeur => _arriveeChauffeur;

  bool _chargementCarte = false;
  bool get chargementCarte => _chargementCarte;

  String? _erreur;
  String? get erreur => _erreur;

  /// Nouvelle liste de demandes : garde les actives et les jumelées.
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

  /// Nouvelle liste de trajets : détecte si un chauffeur vient d'accepter.
  void _surTrajets(List<Trajet> liste) {
    _trajets = liste;
    // Un chauffeur vient d'accepter (ou a changé) : on recalcule le suivi.
    final avant = _chauffeur?.id;
    final nouveau = _trouverChauffeur();
    if (avant != nouveau?.id && _demandeChoisie != null) {
      _calculerSuivi();
    } else if (nouveau != null) {
      // Même chauffeur : on garde sa version la plus récente (statut).
      _chauffeur = nouveau;
      _majPhase();
    }
    notifyListeners();
  }

  /// Erreur de lecture des données.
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

  /// Choisit une demande : trace sa route, puis cherche un chauffeur accepté.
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

  /// Si un chauffeur a accepté : écoute sa position et calcule l'heure
  /// prévue à laquelle il arrive au ramassage.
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
      // Heure prévue : départ + trajet jusqu'au ramassage (arrêts des
      // passagers acceptés avant compris). Seul l'horaire est montré.
      final durees = await _itineraire.dureesSegments(
        _pointsJusquAuRamassage(t, d),
      );
      if (_ferme || id != _calculSuivi) return;
      final sec = durees.fold<int>(0, (s, v) => s + v);
      // Une heure calculée en direct (plus précise) n'est pas écrasée.
      _arriveeChauffeur ??= t.dateHeure.add(Duration(seconds: sec));
    } catch (e) {
      if (_ferme || id != _calculSuivi) return;
      debugPrint('Suivi chauffeur : $e');
    }
    if (_ferme || id != _calculSuivi) return;
    notifyListeners();
  }

  /// Écoute la position du chauffeur [trajetId] (arrête l'écoute précédente).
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
    final i = t.passagersAcceptes.indexWhere((p) => p.demandeId == d.id);
    if (i < 0) return [t.depart, d.depart];
    // pointsItineraire = départ, (ramassage, dépose) par passager, arrivée :
    // le ramassage du passager i est à l'indice 1 + 2i.
    return t.pointsItineraire.sublist(0, 2 + 2 * i);
  }

  /// Nouvelle position du chauffeur : met à jour la distance à la dépose,
  /// la phase et, avant le ramassage, l'heure d'arrivée.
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

  /// Recalcule l'heure d'arrivée au ramassage depuis la position du
  /// chauffeur, en passant par les arrêts qui lui restent avant ce ramassage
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

  /// Arrêts que le chauffeur doit encore faire avant le ramassage de [d] :
  /// pour chaque passager accepté avant lui
  List<Lieu> _arretsRestants(Trajet t, Demande d) {
    final arrets = <Lieu>[];
    for (final p in t.passagersAcceptes) {
      if (p.demandeId == d.id) break;
      if (p.etat == EtatPassager.enAttente) arrets.add(p.depart);
      if (p.etat != EtatPassager.depose) arrets.add(p.arrivee);
    }
    return arrets;
  }

  /// État du passager choisi sur le trajet du chauffeur (confirmé par lui).
  EtatPassager _etatPassager(Trajet t) {
    final id = _demandeChoisie?.id;
    for (final p in t.passagersAcceptes) {
      if (p.demandeId == id) return p.etat;
    }
    return EtatPassager.enAttente;
  }

  /// Avance la phase du suivi selon [RegleSuivi].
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

  /// Crée le lien de suivi à partager (une seule fois par demande) et le
  /// retourne.
  /// Le lien couvre seulement le tronçon ramassage vers dépose ;
  /// il s'active au départ et expire 15 min après la fin (géré par la page web).
  /// État du passager choisi (en attente, à bord, déposé), ou null sans
  /// chauffeur.
  EtatPassager? get etatPassager {
    final t = _chauffeur;
    return t == null ? null : _etatPassager(t);
  }

  /// Vrai pendant une confirmation (lecture de la position, écriture).
  bool _confirmation = false;
  bool get confirmation => _confirmation;

  /// Le passager confirme lui-même l'étape suivante : « Je suis à bord »
  /// puis « Je suis arrivé ». Acceptée seulement s'il est à moins de 150 m
  /// du chauffeur. Retourne un message à afficher.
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
        // Pas encore de profil chauffeur : valeurs neutres.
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
