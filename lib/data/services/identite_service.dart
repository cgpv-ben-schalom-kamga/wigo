import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Identifiant provisoire de l'appareil, en attendant les comptes.
///
/// Permet de reconnaître les trajets publiés depuis ce téléphone.
/// Source : https://pub.dev/packages/shared_preferences
class IdentiteService {
  static const _cle = 'chauffeurId';

  /// Identifiant gardé en mémoire après la première lecture.
  String? _id;

  /// Identifiant de l'appareil, créé et enregistré au premier appel.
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
