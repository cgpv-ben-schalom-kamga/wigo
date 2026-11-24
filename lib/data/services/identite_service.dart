import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Identifiant provisoire de ce téléphone, en attendant les comptes : créé
/// au premier besoin puis gardé sur l'appareil. Sert à reconnaître « mes »
/// trajets (modifier, supprimer, éviter deux départs à la même heure).
/// Source : https://pub.dev/packages/shared_preferences
class IdentiteService {
  static const _cle = 'chauffeurId';

  /// Identifiant déjà lu (évite de relire le stockage).
  String? _id;

  /// Identifiant de l'appareil (créé et enregistré la première fois).
  Future<String> idAppareil() async {
    final dejaLu = _id;
    if (dejaLu != null) return dejaLu;
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_cle);
    if (id == null) {
      final r = Random.secure();
      id = List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
      await prefs.setString(_cle, id);
    }
    _id = id;
    return id;
  }
}
