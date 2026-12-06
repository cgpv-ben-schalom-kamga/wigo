import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import 'dart:async';
import '../../../data/repositories/demande_repository.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/suggestion_lieu.dart';
import '../../../data/repositories/lieu_repository.dart';
import '../../../data/services/identite_service.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../../domain/services/regle_demande.dart';

/// État de l'écran de publication d'une demande et de sa carte.
class PublierDemandeViewModel extends ChangeNotifier {
  PublierDemandeViewModel({
    required this._demandeRepository,
    required this._lieuRepository,
    required this._itineraire,
    required this._identite,
  });

  final DemandeRepository _demandeRepository;
  final LieuRepository _lieuRepository;
  final CalculItineraire _itineraire;
  final IdentiteService _identite;

  // TODO: lire ces valeurs dans `parametres/demande`.
  static const maxPersonnes = 4;
  static const _expirationApresMin = 5;

  /// Indique si la publication est en cours.
  bool _enCours = false;
  bool get enCours => _enCours;

  /// Message d'erreur à afficher, ou null.
  String? _erreur;
  String? get erreur => _erreur;

  /// Départ choisi, ou null.
  Lieu? _depart;
  Lieu? get depart => _depart;
  LatLng? get departPoint =>
      _depart == null ? null : LatLng(_depart!.lat, _depart!.lng);

  /// Destination choisie, ou null.
  Lieu? _arrivee;
  Lieu? get arrivee => _arrivee;
  LatLng? get arriveePoint =>
      _arrivee == null ? null : LatLng(_arrivee!.lat, _arrivee!.lng);

  /// Tracé du départ à la destination.
  List<LatLng> _trace = const [];
  List<LatLng> get trace => _trace;

  /// Indique si le tracé est en cours de calcul.
  bool _chargementTrace = false;
  bool get chargementTrace => _chargementTrace;

  /// Numéro du dernier calcul de tracé, pour ignorer un résultat périmé.
  int _calculTrace = 0;

  /// Suggestions d'adresses pour [texte].
  Future<List<SuggestionLieu>> rechercherLieux(String texte) =>
      _lieuRepository.rechercher(texte);

  /// Coordonnées de la suggestion choisie.
  Future<Lieu> choisirLieu(SuggestionLieu s) => _lieuRepository.choisir(s);

  /// Lieu correspondant à la position de l'appareil.
  Future<Lieu> lieuActuel() => _lieuRepository.lieuActuel();

  /// Ouvre les paramètres de l'application.
  Future<void> ouvrirParametres() => _lieuRepository.ouvrirParametres();

  /// Remplace le départ et met à jour le tracé.
  void majDepart(Lieu? lieu) {
    _depart = lieu;
    _recalculerTrace();
    notifyListeners();
  }

  /// Remplace la destination et met à jour le tracé.
  void majArrivee(Lieu? lieu) {
    _arrivee = lieu;
    _recalculerTrace();
    notifyListeners();
  }

  /// Calcule le tracé quand le départ et la destination sont connus.
  Future<void> _recalculerTrace() async {
    if (_depart == null || _arrivee == null) {
      _trace = const [];
      _chargementTrace = false;
      return;
    }
    final id = ++_calculTrace;
    _chargementTrace = true;
    notifyListeners();
    try {
      final pts = _versLatLng(
        await _itineraire.traceRoute([_depart!, _arrivee!]),
      );
      if (id != _calculTrace) return;
      _trace = pts;
    } catch (e) {
      if (id != _calculTrace) return;
      debugPrint('Tracé demande : $e');
      _trace = const [];
    }
    if (id != _calculTrace) return;
    _chargementTrace = false;
    notifyListeners();
  }

  /// Convertit les points du service en [LatLng] pour la carte.
  List<LatLng> _versLatLng(List<({double lat, double lng})> pts) =>
      [for (final p in pts) LatLng(p.lat, p.lng)];

  /// Publie une demande et indique si la publication a réussi.
  ///
  /// Refusée si cet appareil a déjà la même demande active
  /// ([RegleDemande.doublon]).
  Future<bool> publier({
    required Lieu depart,
    required Lieu arrivee,
    required TypeHeure typeHeure,
    required DateTime heureSouhaitee,
    required int nbPersonnes,
  }) async {
    if (!heureSouhaitee.isAfter(DateTime.now())) {
      _erreur = 'L’heure souhaitée doit être dans le futur.';
      notifyListeners();
      return false;
    }
    _enCours = true;
    _erreur = null;
    notifyListeners();
    try {
      final moi = await _identite.idAppareil();
      final maintenant = DateTime.now();
      final demande = Demande(
        id: '', // La clé est créée par Firebase.
        depart: depart,
        arrivee: arrivee,
        typeHeure: typeHeure,
        heureSouhaitee: heureSouhaitee,
        nbPersonnes: nbPersonnes,
        statut: StatutDemande.active,
        creeLe: maintenant,
        expireLe: heureSouhaitee.add(
          const Duration(minutes: _expirationApresMin),
        ),
        appareilId: moi,
      );
      final toutes = await _demandeRepository
          .demandes()
          .first
          .timeout(const Duration(seconds: 10));
      final doublon = RegleDemande.doublon(
        [for (final d in toutes) if (d.appareilId == moi) d],
        demande,
      );
      if (doublon != null) {
        _erreur = 'Tu as déjà publié cette demande.';
        return false;
      }
      await _demandeRepository
          .publierDemande(demande)
          .timeout(const Duration(seconds: 10));
      return true;
    } on TimeoutException {
      _erreur = 'Connexion trop lente. Vérifie ton réseau et réessaie.';
      return false;
    } catch (_) {
      _erreur = 'Impossible de publier la demande. Réessaie.';
      return false;
    } finally {
      _enCours = false;
      notifyListeners();
    }
  }
}
