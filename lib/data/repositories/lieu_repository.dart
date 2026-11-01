import 'dart:math';

import '../../domain/models/lieu.dart';
import '../../domain/models/suggestion_lieu.dart';
import '../services/places_service.dart';

/// Recherche d'adresses dans la zone de service.
class LieuRepository {
  LieuRepository({required this._placesService});

  final PlacesService _placesService;

  // PROVISOIRE : ces valeurs viendront plus tard de `parametres/zoneService`.
  static const _centreLat = 46.06; // Victoriaville (approximatif, à vérifier)
  static const _centreLng = -71.96;
  static const _rayonM = 15000.0;

  /// Un jeton regroupe la saisie + le choix d'une adresse (facturation Google).
  String _jeton = _nouveauJeton();

  static String _nouveauJeton() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  Future<List<SuggestionLieu>> rechercher(String texte) =>
      _placesService.autocompleter(
        texte: texte,
        jeton: _jeton,
        lat: _centreLat,
        lng: _centreLng,
        rayonM: _rayonM,
      );

  /// Transforme une suggestion choisie en [Lieu], puis ferme la session.
  Future<Lieu> choisir(SuggestionLieu suggestion) async {
    final c = await _placesService.coordonnees(
      placeId: suggestion.placeId,
      jeton: _jeton,
    );
    _jeton = _nouveauJeton();
    return Lieu(libelle: suggestion.libelle, lat: c.lat, lng: c.lng);
  }
}