import 'dart:math';

import '../../domain/models/erreur_localisation.dart';
import '../../domain/models/lieu.dart';
import '../../domain/models/suggestion_lieu.dart';
import '../services/geocodage_service.dart';
import '../services/localisation_service.dart';
import '../services/places_service.dart';

/// Recherche d'adresses dans la zone de service.
class LieuRepository {
  LieuRepository({
    required this._placesService,
    required this._localisationService,
    required this._geocodageService,
  });

  final PlacesService _placesService;
  final LocalisationService _localisationService;
  final GeocodageService _geocodageService;

  // TODO: lire la zone de service dans `parametres/zoneService`.
  static const _centreLat = 46.06;
  static const _centreLng = -71.96;
  static const _rayonM = 15000.0;

  /// Jeton de session qui regroupe la saisie et le choix d'une adresse.
  /// Source : https://developers.google.com/maps/documentation/places/web-service/session-tokens
  String _jeton = _nouveauJeton();

  /// Nouveau jeton de session aléatoire de 32 caractères hexadécimaux.
  static String _nouveauJeton() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  /// Suggestions d'adresses pour [texte] dans la zone de service.
  Future<List<SuggestionLieu>> rechercher(String texte) =>
      _placesService.autocompleter(
        texte: texte,
        jeton: _jeton,
        lat: _centreLat,
        lng: _centreLng,
        rayonM: _rayonM,
      );

  /// Lieu de [suggestion], avec ses coordonnées ; ferme la session.
  Future<Lieu> choisir(SuggestionLieu suggestion) async {
    final c = await _placesService.coordonnees(
      placeId: suggestion.placeId,
      jeton: _jeton,
    );
    _jeton = _nouveauJeton();
    return Lieu(libelle: suggestion.libelle, lat: c.lat, lng: c.lng);
  }

  /// Lieu correspondant à la position actuelle de l'appareil.
  ///
  /// Lance une [ErreurLocalisation] si la lecture est impossible ou si la
  /// position est hors de la zone de service.
  Future<Lieu> lieuActuel() async {
    final position = await _localisationService.positionActuelle();
    final distance = _localisationService.distanceM(
      _centreLat,
      _centreLng,
      position.lat,
      position.lng,
    );
    if (distance > _rayonM) {
      throw const ErreurLocalisation(CauseLocalisation.horsZone);
    }
    String libelle;
    try {
      libelle = await _geocodageService.adresse(
        lat: position.lat,
        lng: position.lng,
      );
    } catch (_) {
      // Sans adresse, on garde les coordonnées avec un libellé de repli.
      libelle =
          'Ma position (${position.lat.toStringAsFixed(5)}, ${position.lng.toStringAsFixed(5)})';
    }
    return Lieu(libelle: libelle, lat: position.lat, lng: position.lng);
  }

  /// Ouvre les paramètres de l'application pour changer la permission.
  Future<void> ouvrirParametres() => _localisationService.ouvrirParametres();
}