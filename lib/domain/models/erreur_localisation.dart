/// Raisons pour lesquelles la position actuelle ne peut pas servir de départ.
enum CauseLocalisation {
  serviceDesactive,
  permissionRefusee,
  permissionRefuseeDefinitivement,
  horsZone,
  delai,
}

/// Erreur prévue (pas un bogue) : l'écran affiche un message adapté à la cause.
class ErreurLocalisation implements Exception {
  const ErreurLocalisation(this.cause);

  final CauseLocalisation cause;
}