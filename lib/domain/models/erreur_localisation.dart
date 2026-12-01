/// Raisons pour lesquelles la position actuelle ne peut pas servir de départ.
enum CauseLocalisation {
  serviceDesactive,
  permissionRefusee,
  permissionRefuseeDefinitivement,
  horsZone,
  delai,
}

/// Erreur levée quand la position de l'appareil ne peut pas être utilisée.
///
/// L'écran affiche un message adapté à sa [cause].
class ErreurLocalisation implements Exception {
  const ErreurLocalisation(this.cause);

  final CauseLocalisation cause;
}