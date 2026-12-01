/// Adresse proposée par Google pendant la saisie, sans coordonnées.
///
/// Source : https://developers.google.com/maps/documentation/places/web-service/place-autocomplete
class SuggestionLieu {
  final String placeId;
  final String libelle;
  final String principal;
  final String secondaire;

  const SuggestionLieu({
    required this.placeId,
    required this.libelle,
    required this.principal,
    required this.secondaire,
  });

  factory SuggestionLieu.fromMap(Map<Object?, Object?> map) {
    final texte = (map['text'] as Map)['text'] as String;
    final format = map['structuredFormat'] as Map?;
    return SuggestionLieu(
      placeId: map['placeId'] as String,
      libelle: texte,
      principal: (format?['mainText'] as Map?)?['text'] as String? ?? texte,
      secondaire: (format?['secondaryText'] as Map?)?['text'] as String? ?? '',
    );
  }
}