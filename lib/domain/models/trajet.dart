import 'lieu.dart';

/// Étape d'un passager accepté pendant le trajet.
enum EtatPassager {
  enAttente,
  aBord,
  depose
}

/// Passager accepté sur un trajet.
///
/// Garde une copie de son ramassage et de sa dépose : l'itinéraire du
/// chauffeur ne dépend plus de la demande d'origine.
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

  /// Copie de ce passager avec un autre [etat].
  ///
  /// L'objet est immuable : on le remplace par une copie au lieu de le
  /// modifier.
  /// Source : https://docs.flutter.dev/app-architecture/recommendations
  PassagerAccepte copyWith({EtatPassager? etat}) => PassagerAccepte(
    demandeId: demandeId,
    depart: depart,
    arrivee: arrivee,
    nbPersonnes: nbPersonnes,
    etat: etat ?? this.etat,
  );

  /// Convertit le passager pour l'écrire dans la base de données.
  Map<String, Object?> toMap() => {
    'demandeId': demandeId,
    'depart': depart.toMap(),
    'arrivee': arrivee.toMap(),
    'nbPersonnes': nbPersonnes,
    'etat': etat.name,
  };

  /// Crée un passager à partir des données lues dans la base.
  factory PassagerAccepte.fromMap(Map<Object?, Object?> map) => PassagerAccepte(
    demandeId: map['demandeId'] as String,
    depart: Lieu.fromMap(Map<Object?, Object?>.from(map['depart'] as Map)),
    arrivee: Lieu.fromMap(Map<Object?, Object?>.from(map['arrivee'] as Map)),
    nbPersonnes: (map['nbPersonnes'] as num).toInt(),
    // Les données écrites avant l'ajout de l'état sont « en attente ».
    etat: map['etat'] is String
        ? EtatPassager.values.byName(map['etat'] as String)
        : EtatPassager.enAttente,
  );
}

/// Étape d'un trajet : planifié, en cours (après Démarrer), terminé.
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

  /// Crée une position à partir des données lues dans la base.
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

  /// Places encore libres, diminuées à chaque passager accepté.
  final int placesDisponibles;

  /// Passagers acceptés, dans l'ordre d'acceptation.
  final List<PassagerAccepte> passagersAcceptes;
  final StatutTrajet statut;
  final DateTime? debutLe;
  final DateTime? finLe;

  /// Liens de suivi créés sur ce trajet : jeton vers id de la demande.
  ///
  /// Lu seulement : il est écrit à la création d'un lien et absent de
  /// [toMap].
  final Map<String, String> liensSuivi;

  /// Identifiant du téléphone qui a publié le trajet.
  ///
  /// Provisoire, en attendant les comptes ; null pour les anciens trajets.
  final String? chauffeurId;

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

  /// Indique si le trajet est en cours.
  bool get enCours => statut == StatutTrajet.enCours;

  /// Indique si le trajet est terminé.
  bool get termine => statut == StatutTrajet.termine;

  /// Arrêts de l'itinéraire principal : départ, ramassage et dépose de chaque
  /// passager dans l'ordre d'acceptation, puis arrivée.
  ///
  /// L'ordre n'est pas encore optimisé pour raccourcir le trajet.
  List<Lieu> get pointsItineraire => [
    depart,
    for (final p in passagersAcceptes) ...[p.depart, p.arrivee],
    arrivee,
  ];

  /// Copie de ce trajet avec les champs donnés remplacés.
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

  /// Convertit le trajet pour l'écrire dans la base de données.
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

  /// Crée un trajet à partir des données lues dans la base.
  factory Trajet.fromMap(String id, Map<String, Object?> map) => Trajet(
    id: id,
    depart: Lieu.fromMap(Map<Object?, Object?>.from(map['depart'] as Map)),
    arrivee: Lieu.fromMap(Map<Object?, Object?>.from(map['arrivee'] as Map)),
    dateHeure: DateTime.parse(map['dateHeure'] as String),
    placesDisponibles: (map['placesDisponibles'] as num).toInt(),
    passagersAcceptes: _lirePassagers(map['passagersAcceptes']),
    // Les trajets écrits avant l'ajout du statut sont « planifiés ».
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


  /// Lit les liens de suivi ; les anciens jetons marqués `true` sont ignorés.
  static Map<String, String> _lireLiens(Object? brut) {
    if (brut is! Map) return const {};
    return {
      for (final e in brut.entries)
        if (e.value is String) '${e.key}': e.value as String,
    };
  }

  /// Lit la liste des passagers acceptés.
  ///
  /// Firebase peut la renvoyer en `List`, en `Map` indexée, ou `null`.
  /// Source : https://firebase.google.com/docs/database/flutter/structure-data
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
