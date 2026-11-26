import '../models/trajet.dart';

/// Qui peut faire passer un passager « à bord » puis « déposé », et quand.
///
/// Décision du projet : le chauffeur conduit avec Google Maps et ne doit pas
/// manipuler son téléphone (Code de la sécurité routière, art. 443.1). Le
/// passager confirme donc lui-même ; une détection automatique (chauffeur
/// arrêté près du point) sert de filet ; le chauffeur peut corriger une fois
/// stationné. La première confirmation valable l'emporte.
abstract final class RegleConfirmation {
  /// Distance maximale entre le passager et le chauffeur pour que la
  /// confirmation du passager soit acceptée.
  static const confirmationPassagerM = 150.0;

  /// Distance maximale au point (ramassage ou dépose) pour la détection
  /// automatique.
  static const arretAuPointM = 100.0;

  /// Durée sans déplacement qui compte comme un arrêt (le GPS n'envoie une
  /// position qu'après 15 m parcourus).
  static const dureeArret = Duration(seconds: 30);

  /// Vrai si [nouvel] fait avancer [actuel] (en attente → à bord → déposé) ;
  /// un état ne recule jamais.
  static bool avance(EtatPassager actuel, EtatPassager nouvel) =>
      nouvel.index > actuel.index;

  /// État suivant de [actuel], ou null s'il est déjà déposé.
  static EtatPassager? suivant(EtatPassager actuel) => switch (actuel) {
    EtatPassager.enAttente => EtatPassager.aBord,
    EtatPassager.aBord => EtatPassager.depose,
    EtatPassager.depose => null,
  };

  /// Vrai si la confirmation du passager est crédible : il est à moins de
  /// [confirmationPassagerM] du chauffeur.
  static bool confirmationPassagerValide(double distanceAuChauffeurM) =>
      distanceAuChauffeurM <= confirmationPassagerM;

  /// Vrai si le chauffeur est arrêté au point : à moins de [arretAuPointM]
  /// et sans nouvelle position depuis au moins [dureeArret].
  static bool arreteAuPoint({
    required double distanceAuPointM,
    required DateTime derniereMaj,
    required DateTime maintenant,
  }) =>
      distanceAuPointM <= arretAuPointM &&
      maintenant.difference(derniereMaj) >= dureeArret;
}
