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

/// État et logique de l'écran « Publier un trajet » (ou « Modifier le
/// trajet »), y compris la carte de saisie : marqueur du départ, puis tracé
/// dès que la destination est choisie.
class PublierTrajetViewModel extends ChangeNotifier {

  PublierTrajetViewModel({
    required this._trajetRepository,
    required this._lieuRepository,
    required this._itineraire,
    required this._identite,
    this._aModifier,
  }) {
    // Modification : la carte part des adresses du trajet.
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

  /// Trajet en cours de modification (null pour une nouvelle publication).
  final Trajet? _aModifier;

  /// Vrai si l'écran modifie un trajet existant.
  bool get estModification => _aModifier != null;

  /// Faux si l'heure et les adresses sont verrouillées (passager accepté).
  bool get itineraireModifiable {
    final t = _aModifier;
    return t == null || RegleTrajet.itineraireModifiable(t);
  }

  bool _enCours = false;
  bool get enCours => _enCours;

  String? _erreur;
  String? get erreur => _erreur;

  // --- État de la carte de saisie ---

  Lieu? _depart;
  Lieu? get depart => _depart;
  LatLng? get departPoint =>
      _depart == null ? null : LatLng(_depart!.lat, _depart!.lng);

  Lieu? _arrivee;
  Lieu? get arrivee => _arrivee;
  LatLng? get arriveePoint =>
      _arrivee == null ? null : LatLng(_arrivee!.lat, _arrivee!.lng);

  List<LatLng> _trace = const [];
  List<LatLng> get trace => _trace;

  bool _chargementTrace = false;
  bool get chargementTrace => _chargementTrace;

  /// Numéro du dernier calcul de tracé (un résultat plus ancien est ignoré).
  int _calculTrace = 0;

  /// Suggestions d'adresses pour [texte].
  Future<List<SuggestionLieu>> rechercherLieux(String texte) =>
      _lieuRepository.rechercher(texte);
  /// Coordonnées de la suggestion choisie.
  Future<Lieu> choisirLieu(SuggestionLieu s) => _lieuRepository.choisir(s);

  /// Lieu de la position actuelle (bouton « Utiliser ma position »).
  Future<Lieu> lieuActuel() => _lieuRepository.lieuActuel();

  /// Ouvre les paramètres de l'app (permission de localisation refusée).
  Future<void> ouvrirParametres() => _lieuRepository.ouvrirParametres();

  /// Nouveau départ choisi (ou effacé) : met à jour le marqueur et le tracé.
  void majDepart(Lieu? lieu) {
    _depart = lieu;
    _recalculerTrace();
    notifyListeners();
  }

  /// Nouvelle destination choisie (ou effacée) : met à jour le tracé.
  void majArrivee(Lieu? lieu) {
    _arrivee = lieu;
    _recalculerTrace();
    notifyListeners();
  }

  /// Calcule le tracé départ → arrivée quand les deux sont connus.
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

  /// Publie le trajet, ou enregistre la modification. Refuse si ce téléphone
  /// a déjà un trajet actif qui part le même jour à la même heure. Retourne
  /// `true` si l'enregistrement a réussi.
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

      // Firebase met l'écriture en file hors-ligne sans jamais répondre :
      // le timeout coupe l'attente pour ne pas bloquer le spinner.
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
        // L'id reste vide : Firebase génère la vraie clé avec push().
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
