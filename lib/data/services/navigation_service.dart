import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Ouverture de la navigation dans une application externe.
/// Source : https://pub.dev/packages/url_launcher
class NavigationService {
  /// Ouvre [lien] dans Google Maps, ou à défaut dans le navigateur.
  ///
  /// Retourne false si aucune application n'a pu l'ouvrir.
  Future<bool> ouvrir(Uri lien) async {
    try {
      return await launchUrl(lien, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Navigation : $e');
      return false;
    }
  }
}
