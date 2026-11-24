/// Raisons pour lesquelles la position actuelle ne peut pas servir de départ.
enum CauseLocalisation {
  serviceDesactive,
  permissionRefusee,
  permissionRefuseeDefinitivement,
  horsZone,
  delai,
}

/// Classe definissant les erreurs prévu dans l'application
class ErreurLocalisation implements Exception {
  const ErreurLocalisation(this.cause);

  final CauseLocalisation cause;
}