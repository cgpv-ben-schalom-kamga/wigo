/// Une proposition de Google pendant la saisie (pas encore de coordonnées).
class SuggestionLieu {
  final String placeId;
  final String libelle;    // texte complet, ex. « 12 Rue Notre-Dame, Victoriaville »
  final String principal;  // partie en gras
  final String secondaire; // le reste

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