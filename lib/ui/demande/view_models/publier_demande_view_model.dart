import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import 'dart:async';
import '../../../data/repositories/demande_repository.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/suggestion_lieu.dart';
import '../../../data/repositories/lieu_repository.dart';
import '../../../domain/services/calcul_itineraire.dart';

/// État et logique de l'écran « Je cherche un trajet », y compris la carte de
/// saisie : marqueur du départ, puis tracé dès que la destination est choisie.
class PublierDemandeViewModel extends ChangeNotifier {
  PublierDemandeViewModel({
    required this._demandeRepository,
    required this._lieuRepository,
    required this._itineraire,
  });

  final DemandeRepository _demandeRepository;
  final LieuRepository _lieuRepository;
  final CalculItineraire _itineraire;

  // TODO: PROVISOIRE : ces valeurs viendront plus tard du nœud `parametres`
  // (demande.maxPersonnes et demande.expirationApresMin).
  static const maxPersonnes = 4;
  static const _expirationApresMin = 5;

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
      debugPrint('Tracé demande : $e');
      _trace = const [];
    }
    if (id != _calculTrace) return;
    _chargementTrace = false;
    notifyListeners();
  }

  /// Convertit les points du service en latitude et longitude pour la carte.
  List<LatLng> _versLatLng(List<({double lat, double lng})> pts) =>
      [for (final p in pts) LatLng(p.lat, p.lng)];

  /// Publie une demande. Retourne `true` si la publication a réussi.
  Future<bool> publier({
    required Lieu depart,
    required Lieu arrivee,
    required TypeHeure typeHeure,
    required DateTime heureSouhaitee,
    required int nbPersonnes,
  }) async {
    // Une demande dans le passé n'aurait aucun sens.
    if (!heureSouhaitee.isAfter(DateTime.now())) {
      _erreur = 'L’heure souhaitée doit être dans le futur.';
      notifyListeners();
      return false;
    }
    _enCours = true;
    _erreur = null;
    notifyListeners();
    try {
      final maintenant = DateTime.now();
      final demande = Demande(
        id: '', // Firebase génère la vraie clé avec push().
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
      );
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
