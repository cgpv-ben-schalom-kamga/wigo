import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Ouvre la navigation dans une application externe (Google Maps).
/// Source : https://pub.dev/packages/url_launcher
class NavigationService {
  /// Ouvre [lien] hors de Wigo (Google Maps s'il est installé, sinon le
  /// navigateur). Retourne false si rien n'a pu l'ouvrir.
  Future<bool> ouvrir(Uri lien) async {
    try {
      return await launchUrl(lien, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Navigation : $e');
      return false;
    }
  }
}
