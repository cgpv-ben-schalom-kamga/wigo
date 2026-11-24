import 'lieu.dart';


enum EtatPassager {
  enAttente,
  aBord,
  depose
}

/// Class representant un passager accepter sur un trajet.
class PassagerAccepte {
  final String demandeId;
  final Lieu depart;
  final Lieu arrivee;
  final int nbPersonnes;

  final EtatPassager etat;

  const PassagerAccepte({
    required this.demandeId,
    required this.depart,
    required this.arrivee,
    required this.nbPersonnes,
    this.etat = EtatPassager.enAttente,
  });

  /// PassagerAccepte est immuable : on ne le modifie pas, on crée une copie
  /// avec les champs changés (les autres sont repris). La copie remplace
  /// ensuite l'ancien objet là où il est rangé.
  PassagerAccepte copyWith({EtatPassager? etat}) => PassagerAccepte(
    demandeId: demandeId,
    depart: depart,
    arrivee: arrivee,
    nbPersonnes: nbPersonnes,
    etat: etat ?? this.etat,
  );

  /// Convertit le passager en Map pour l'écrire dans la bd
  Map<String, Object?> toMap() => {
    'demandeId': demandeId,
    'depart': depart.toMap(),
    'arrivee': arrivee.toMap(),
    'nbPersonnes': nbPersonnes,
    'etat': etat.name,
  };

  /// Conversion des données recuperer dans la BD
  /// en format lisible par l'application.
  factory PassagerAccepte.fromMap(Map<Object?, Object?> map) => PassagerAccepte(
    demandeId: map['demandeId'] as String,
    depart: Lieu.fromMap(Map<Object?, Object?>.from(map['depart'] as Map)),
    arrivee: Lieu.fromMap(Map<Object?, Object?>.from(map['arrivee'] as Map)),
    nbPersonnes: (map['nbPersonnes'] as num).toInt(),
    // Anciennes données sans état : en attente.
    etat: map['etat'] is String
        ? EtatPassager.values.byName(map['etat'] as String)
        : EtatPassager.enAttente,
  );
}

enum StatutTrajet {
  planifie,
  enCours,
  termine
}

/// Dernière position GPS publiée par le chauffeur pendant le trajet.
class PositionChauffeur {
  final double lat;
  final double lng;
  final DateTime majLe;

  const PositionChauffeur({
    required this.lat,
    required this.lng,
    required this.majLe,
  });

  /// Conversion depuis la base de données.
  factory PositionChauffeur.fromMap(Map<Object?, Object?> map) =>
      PositionChauffeur(
        lat: (map['lat'] as num).toDouble(),
        lng: (map['lng'] as num).toDouble(),
        majLe: DateTime.parse(map['majLe'] as String),
      );
}

/// Trajet publié par un chauffeur.
class Trajet {
  final String id;
  final Lieu depart;
  final Lieu arrivee;
  final DateTime dateHeure;
  final int placesDisponibles;
  final List<PassagerAccepte> passagersAcceptes;
  final StatutTrajet statut;
  final DateTime? debutLe;
  final DateTime? finLe;

  /// Liens de suivi créés sur ce trajet
  final Map<String, String> liensSuivi;

  /// Identifiant provisoire du téléphone qui a publié le trajet (en attendant
  /// les comptes) ; null pour les anciens trajets.
  final String? chauffeurId;

  /// Constructeur
  const Trajet({
    required this.id,
    required this.depart,
    required this.arrivee,
    required this.dateHeure,
    required this.placesDisponibles,
    this.passagersAcceptes = const [],
    this.statut = StatutTrajet.planifie,
    this.debutLe,
    this.finLe,
    this.liensSuivi = const {},
    this.chauffeurId,
  });

  /// Raccourcis sur [statut].
  bool get enCours => statut == StatutTrajet.enCours;
  bool get termine => statut == StatutTrajet.termine;

  /// Arrêts de l'itinéraire principal
  List<Lieu> get pointsItineraire => [
    depart,
    for (final p in passagersAcceptes) ...[p.depart, p.arrivee],
    arrivee,
  ];

  /// Copie du trajet avec certains champs changés.
  Trajet copyWith({
    Lieu? depart,
    Lieu? arrivee,
    DateTime? dateHeure,
    int? placesDisponibles,
    List<PassagerAccepte>? passagersAcceptes,
    StatutTrajet? statut,
    DateTime? debutLe,
    DateTime? finLe,
  }) => Trajet(
    id: id,
    depart: depart ?? this.depart,
    arrivee: arrivee ?? this.arrivee,
    dateHeure: dateHeure ?? this.dateHeure,
    placesDisponibles: placesDisponibles ?? this.placesDisponibles,
    passagersAcceptes: passagersAcceptes ?? this.passagersAcceptes,
    statut: statut ?? this.statut,
    debutLe: debutLe ?? this.debutLe,
    finLe: finLe ?? this.finLe,
    liensSuivi: liensSuivi,
    chauffeurId: chauffeurId,
  );

  /// Transformer les objects en données brut (json) avant
  /// de les stocker en bd
  Map<String, Object?> toMap() => {
    'depart': depart.toMap(),
    'arrivee': arrivee.toMap(),
    'dateHeure': dateHeure.toIso8601String(),
    'placesDisponibles': placesDisponibles,
    'passagersAcceptes': [for (final p in passagersAcceptes) p.toMap()],
    'statut': statut.name,
    'debutLe': debutLe?.toIso8601String(),
    'finLe': finLe?.toIso8601String(),
    if (chauffeurId != null) 'chauffeurId': chauffeurId,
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
    // Anciens trajets sans statut : planifié.
    statut: map['statut'] is String
        ? StatutTrajet.values.byName(map['statut'] as String)
        : StatutTrajet.planifie,
    debutLe: map['debutLe'] is String
        ? DateTime.parse(map['debutLe'] as String)
        : null,
    finLe: map['finLe'] is String ? DateTime.parse(map['finLe'] as String) : null,
    liensSuivi: _lireLiens(map['suivis']),
    chauffeurId: map['chauffeurId'] as String?,
  );


  static Map<String, String> _lireLiens(Object? brut) {
    if (brut is! Map) return const {};
    return {
      for (final e in brut.entries)
        if (e.value is String) '${e.key}': e.value as String,
    };
  }

  /// Lit la liste des passagers acceptés.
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
