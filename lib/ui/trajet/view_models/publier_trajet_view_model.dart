import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/trajet.dart';

import '../../../data/repositories/lieu_repository.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/suggestion_lieu.dart';
import '../../../domain/services/calcul_itineraire.dart';

/// État et logique de l'écran « Publier un trajet », y compris la carte de
/// saisie : marqueur du départ, puis tracé dès que la destination est choisie.
class PublierTrajetViewModel extends ChangeNotifier {

  PublierTrajetViewModel({
    required this._trajetRepository,
    required this._lieuRepository,
    required this._itineraire,
  });

  final TrajetRepository _trajetRepository;
  final LieuRepository _lieuRepository;
  final CalculItineraire _itineraire;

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

  /// Publie un trajet. Retourne `true` si la publication a réussi.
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
      // L'id reste vide : Firebase génère la vraie clé avec push().
      final trajet = Trajet(
        id: '',
        depart: depart,
        arrivee: arrivee,
        dateHeure: dateHeure,
        placesDisponibles: placesDisponibles,
      );
      // Firebase met l'écriture en file hors-ligne sans jamais répondre :
      // le timeout coupe l'attente pour ne pas bloquer le spinner.
      await _trajetRepository
          .publierTrajet(trajet)
          .timeout(const Duration(seconds: 10));
      return true;
    } on TimeoutException {
      _erreur = 'Connexion trop lente. Vérifie ton réseau et réessaie.';
      return false;
    } catch (_) {
      _erreur = 'Impossible de publier le trajet. Réessaie.';
      return false;
    } finally {
      _enCours = false;
      notifyListeners();
    }
  }
}
