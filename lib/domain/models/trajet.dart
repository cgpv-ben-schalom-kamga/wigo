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

/// Cycle de vie d'un trajet. Le suivi en direct et le lien partageable ne
/// fonctionnent qu'en « enCours » (démarrer = consentement du chauffeur au
/// suivi) ; après « termine », le lien reste lisible 15 minutes.
enum StatutTrajet { planifie, enCours, termine }

/// Dernière position publiée par le chauffeur pendant un trajet en cours.
///
/// Stockée dans un nœud séparé (`positions/{trajetId}`), lisible publiquement
/// par la page de suivi, et qui ne contient jamais les adresses du trajet.
class PositionChauffeur {
  final double lat;
  final double lng;
  final DateTime majLe;

  const PositionChauffeur({
    required this.lat,
    required this.lng,
    required this.majLe,
  });

  factory PositionChauffeur.fromMap(Map<Object?, Object?> map) =>
      PositionChauffeur(
        lat: (map['lat'] as num).toDouble(),
        lng: (map['lng'] as num).toDouble(),
        majLe: DateTime.parse(map['majLe'] as String),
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

  /// Statut du trajet (planifié par défaut).
  final StatutTrajet statut;

  /// Début réel (bouton Démarrer) et fin réelle (bouton Terminer).
  final DateTime? debutLe;
  final DateTime? finLe;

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
  });

  bool get enCours => statut == StatutTrajet.enCours;
  bool get termine => statut == StatutTrajet.termine;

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
    StatutTrajet? statut,
    DateTime? debutLe,
    DateTime? finLe,
  }) => Trajet(
    id: id,
    depart: depart,
    arrivee: arrivee,
    dateHeure: dateHeure,
    placesDisponibles: placesDisponibles ?? this.placesDisponibles,
    passagersAcceptes: passagersAcceptes ?? this.passagersAcceptes,
    statut: statut ?? this.statut,
    debutLe: debutLe ?? this.debutLe,
    finLe: finLe ?? this.finLe,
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
