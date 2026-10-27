

class Trajet {
  final String id;
  final String depart;
  final String arrivee;
  final DateTime dateHeure;
  final int placesDisponibles;

  /// Constructeur
  const Trajet({
    required this.id,
    required this.depart,
    required this.arrivee,
    required this.dateHeure,
    required this.placesDisponibles,
  });

  /// Transformer les objects en données brut (json) avant
  /// de les stocker en bd
  Map<String, Object?> toMap() => {
    'depart': depart,
    'arrivee': arrivee,
    'dateHeure': dateHeure.toIso8601String(),
    'placesDisponibles': placesDisponibles,
  };

  ///Transforme les données brut (json) en objet
  ///lisisble par l'application
  factory Trajet.fromMap(String id, Map<String, Object?> map) => Trajet(
    id: id,
    depart: map['depart'] as String,
    arrivee: map['arrivee'] as String,
    dateHeure: DateTime.parse(map['dateHeure'] as String),
    placesDisponibles: (map['placesDisponibles'] as num).toInt(),
  );
}