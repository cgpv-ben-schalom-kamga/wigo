import '../models/trajet.dart';

/// Règles pour passer un passager « à bord », puis « déposé ».
///
/// Le chauffeur conduit et ne doit pas manipuler son téléphone : le passager
/// confirme lui-même, une détection automatique sert de filet, et le
/// chauffeur peut corriger une fois stationné.
/// Source : Code de la sécurité routière du Québec, art. 443.1.
abstract final class RegleConfirmation {
  /// Distance maximale au chauffeur pour qu'une confirmation du passager soit
  /// acceptée.
  static const confirmationPassagerM = 150.0;

  /// Distance maximale au ramassage ou à la dépose pour la détection
  /// automatique.
  static const arretAuPointM = 100.0;

  /// Durée sans nouvelle position qui compte comme un arrêt.
  ///
  /// Le GPS n'envoie une position qu'après 15 m parcourus.
  static const dureeArret = Duration(seconds: 30);

  /// Indique si [nouvel] vient après [actuel] ; un état ne recule jamais.
  static bool avance(EtatPassager actuel, EtatPassager nouvel) =>
      nouvel.index > actuel.index;

  /// État suivant de [actuel], ou null s'il est déjà déposé.
  static EtatPassager? suivant(EtatPassager actuel) => switch (actuel) {
    EtatPassager.enAttente => EtatPassager.aBord,
    EtatPassager.aBord => EtatPassager.depose,
    EtatPassager.depose => null,
  };

  /// Indique si un passager à [distanceAuChauffeurM] du chauffeur peut
  /// confirmer.
  static bool confirmationPassagerValide(double distanceAuChauffeurM) =>
      distanceAuChauffeurM <= confirmationPassagerM;

  /// Indique si le chauffeur est arrêté près du point.
  ///
  /// Il doit être à moins de [arretAuPointM] et sans nouvelle position depuis
  /// [dureeArret].
  static bool arreteAuPoint({
    required double distanceAuPointM,
    required DateTime derniereMaj,
    required DateTime maintenant,
  }) =>
      distanceAuPointM <= arretAuPointM &&
      maintenant.difference(derniereMaj) >= dureeArret;
}
