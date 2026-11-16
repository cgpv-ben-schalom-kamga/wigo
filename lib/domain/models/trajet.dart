import 'lieu.dart';

/// Un passager que le conducteur a accepté sur son trajet.
///
/// On garde une copie des points de ramassage et de dépose (et non une
/// simple référence à la demande) : l'itinéraire principal du conducteur
/// doit rester stable même si la demande d'origine change ou disparaît.
class PassagerAccepte {
  final String demandeId;
  final Lieu depart;
  final Lieu arrivee;
  final int nbPersonnes;

  const PassagerAccepte({
    required this.demandeId,
    required this.depart,
    required this.arrivee,
    required this.nbPersonnes,
  });

  Map<String, Object?> toMap() => {
    'demandeId': demandeId,
    'depart': depart.toMap(),
    'arrivee': arrivee.toMap(),
    'nbPersonnes': nbPersonnes,
  };

  factory PassagerAccepte.fromMap(Map<Object?, Object?> map) => PassagerAccepte(
    demandeId: map['demandeId'] as String,
    depart: Lieu.fromMap(Map<Object?, Object?>.from(map['depart'] as Map)),
    arrivee: Lieu.fromMap(Map<Object?, Object?>.from(map['arrivee'] as Map)),
    nbPersonnes: (map['nbPersonnes'] as num).toInt(),
  );
}

class Trajet {
  final String id;
  final Lieu depart;
  final Lieu arrivee;
  final DateTime dateHeure;

  /// Places encore libres (déjà diminué des passagers acceptés).
  final int placesDisponibles;

  /// Passagers acceptés, dans l'ordre d'acceptation. Détermine l'itinéraire
  /// principal : chaque acceptation ajoute un ramassage et une dépose.
  final List<PassagerAccepte> passagersAcceptes;

  /// Constructeur
  const Trajet({
    required this.id,
    required this.depart,
    required this.arrivee,
    required this.dateHeure,
    required this.placesDisponibles,
    this.passagersAcceptes = const [],
  });

  /// Points de l'itinéraire principal, dans l'ordre : départ du conducteur,
  /// puis pour chaque passager accepté son ramassage et sa dépose, puis
  /// l'arrivée. Sans passager, c'est simplement `[départ, arrivée]`.
  ///
  /// Implémentation volontairement simple (ordre d'acceptation) : l'ordre
  /// optimal des arrêts pourra être amélioré plus tard.
  List<Lieu> get pointsItineraire => [
    depart,
    for (final p in passagersAcceptes) ...[p.depart, p.arrivee],
    arrivee,
  ];

  /// Copie modifiée : sert à appliquer une acceptation localement.
  Trajet copyWith({
    int? placesDisponibles,
    List<PassagerAccepte>? passagersAcceptes,
  }) => Trajet(
    id: id,
    depart: depart,
    arrivee: arrivee,
    dateHeure: dateHeure,
    placesDisponibles: placesDisponibles ?? this.placesDisponibles,
    passagersAcceptes: passagersAcceptes ?? this.passagersAcceptes,
  );

  /// Transformer les objects en données brut (json) avant
  /// de les stocker en bd
  Map<String, Object?> toMap() => {
    'depart': depart.toMap(),
    'arrivee': arrivee.toMap(),
    'dateHeure': dateHeure.toIso8601String(),
    'placesDisponibles': placesDisponibles,
    'passagersAcceptes': [for (final p in passagersAcceptes) p.toMap()],
  };

  ///Transforme les données brut (json) en objet
  ///lisisble par l'application
  factory Trajet.fromMap(String id, Map<String, Object?> map) => Trajet(
    id: id,
    depart: Lieu.fromMap(Map<Object?, Object?>.from(map['depart'] as Map)),
    arrivee: Lieu.fromMap(Map<Object?, Object?>.from(map['arrivee'] as Map)),
    dateHeure: DateTime.parse(map['dateHeure'] as String),
    placesDisponibles: (map['placesDisponibles'] as num).toInt(),
    passagersAcceptes: _lirePassagers(map['passagersAcceptes']),
  );

  /// Firebase peut renvoyer une liste soit comme `List`, soit comme `Map`
  /// indexée (ou `null` si le champ n'existe pas). On couvre les trois cas.
  static List<PassagerAccepte> _lirePassagers(Object? brut) {
    final Iterable<Object?> valeurs;
    if (brut is List) {
      valeurs = brut;
    } else if (brut is Map) {
      valeurs = brut.values;
    } else {
      return const [];
    }
    return [
      for (final v in valeurs)
        if (v is Map) PassagerAccepte.fromMap(Map<Object?, Object?>.from(v)),
    ];
  }
}
