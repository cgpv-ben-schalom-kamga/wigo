class Lieu {
  final String libelle;
  final double lat;
  final double lng;

  const Lieu({required this.libelle, required this.lat, required this.lng});

  Map<String, Object?> toMap() => {'libelle': libelle, 'lat': lat, 'lng': lng};

  /// Firebase renvoie les objets imbriqués en `Map<Object?, Object?>`.
  factory Lieu.fromMap(Map<Object?, Object?> map) => Lieu(
    libelle: map['libelle'] as String,
    lat: (map['lat'] as num).toDouble(),
    lng: (map['lng'] as num).toDouble(),
  );
}