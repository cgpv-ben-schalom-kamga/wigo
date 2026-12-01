import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/repositories/trajet_repository.dart';
import '../../../data/services/identite_service.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/regle_trajet.dart';

import '../../../data/repositories/lieu_repository.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/suggestion_lieu.dart';
import '../../../domain/services/calcul_itineraire.dart';

/// État de l'écran de publication ou de modification d'un trajet.
class PublierTrajetViewModel extends ChangeNotifier {

  PublierTrajetViewModel({
    required this._trajetRepository,
    required this._lieuRepository,
    required this._itineraire,
    required this._identite,
    this._aModifier,
  }) {
    final t = _aModifier;
    if (t != null) {
      _depart = t.depart;
      _arrivee = t.arrivee;
      _recalculerTrace();
    }
  }

  final TrajetRepository _trajetRepository;
  final LieuRepository _lieuRepository;
  final CalculItineraire _itineraire;
  final IdentiteService _identite;

  /// Trajet modifié, ou null pour une nouvelle publication.
  final Trajet? _aModifier;

  /// Indique si l'écran modifie un trajet existant.
  bool get estModification => _aModifier != null;

  /// Indique si l'heure et les adresses peuvent changer.
  bool get itineraireModifiable {
    final t = _aModifier;
    return t == null || RegleTrajet.itineraireModifiable(t);
  }

  /// Indique si l'enregistrement est en cours.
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
      debugPrint('Tracé publier : $e');
      _trace = const [];
    }
    if (id != _calculTrace) return;
    _chargementTrace = false;
    notifyListeners();
  }

  /// Convertit les points du service en [LatLng] pour la carte.
  List<LatLng> _versLatLng(List<({double lat, double lng})> pts) =>
      [for (final p in pts) LatLng(p.lat, p.lng)];

  /// Publie ou modifie le trajet et indique si l'enregistrement a réussi.
  ///
  /// Refusé en cas de conflit d'horaire ([RegleTrajet.conflitHoraire]).
  Future<bool> publier({
    required Lieu depart,
    required Lieu arrivee,
    required DateTime dateHeure,
    required int placesDisponibles,
  }) async {
    _enCours = true;
    _erreur = null;
    notifyListeners();
    try {
      final moi = await _identite.idAppareil();
      final tous = await _trajetRepository
          .trajets()
          .first
          .timeout(const Duration(seconds: 10));
      final conflit = RegleTrajet.conflitHoraire(
        [for (final t in tous) if (t.chauffeurId == moi) t],
        dateHeure,
        saufId: _aModifier?.id,
      );
      if (conflit != null) {
        final h = dateHeure.hour.toString().padLeft(2, '0');
        final m = dateHeure.minute.toString().padLeft(2, '0');
        _erreur = 'Tu as déjà un trajet qui part à $h:$m ce jour-là.';
        return false;
      }

      // Hors ligne, Firebase garde l'écriture en attente sans répondre ;
      // le délai maximal évite un chargement sans fin.
      // Source : https://firebase.google.com/docs/database/flutter/offline-capabilities
      final existant = _aModifier;
      if (existant != null) {
        await _trajetRepository
            .modifierTrajet(existant.copyWith(
              depart: depart,
              arrivee: arrivee,
              dateHeure: dateHeure,
              placesDisponibles: placesDisponibles,
            ))
            .timeout(const Duration(seconds: 10));
      } else {
        // L'id reste vide : la clé est créée par Firebase.
        final trajet = Trajet(
          id: '',
          depart: depart,
          arrivee: arrivee,
          dateHeure: dateHeure,
          placesDisponibles: placesDisponibles,
          chauffeurId: moi,
        );
        await _trajetRepository
            .publierTrajet(trajet)
            .timeout(const Duration(seconds: 10));
      }
      return true;
    } on TimeoutException {
      _erreur = 'Connexion trop lente. Vérifie ton réseau et réessaie.';
      return false;
    } catch (_) {
      _erreur = estModification
          ? 'Impossible d\'enregistrer la modification. Réessaie.'
          : 'Impossible de publier le trajet. Réessaie.';
      return false;
    } finally {
      _enCours = false;
      notifyListeners();
    }
  }
}
