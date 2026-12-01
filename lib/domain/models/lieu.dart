/// Adresse choisie par l'utilisateur, avec ses coordonnées.
class Lieu {
  /// Adresse affichée, par exemple « 475 Boul. des Bois-Francs Nord ».
  final String libelle;
  final double lat;
  final double lng;

  const Lieu({required this.libelle, required this.lat, required this.lng});

  /// Convertit le lieu pour l'écrire dans la base de données.
  Map<String, Object?> toMap() => {'libelle': libelle, 'lat': lat, 'lng': lng};

  /// Crée un lieu à partir des données lues dans la base.
  factory Lieu.fromMap(Map<Object?, Object?> map) => Lieu(
    libelle: map['libelle'] as String,
    lat: (map['lat'] as num).toDouble(),
    lng: (map['lng'] as num).toDouble(),
  );
}