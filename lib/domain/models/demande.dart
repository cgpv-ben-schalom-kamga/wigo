import 'lieu.dart';

/// Heure visée par le passager : départ ou arrivée.
enum TypeHeure {
  depart,
  arrivee
}

/// Étape d'une demande, de sa publication à son jumelage.
enum StatutDemande {
  active,
  jumelee,
  expiree,
  annulee
}

/// Demande de trajet publiée par un passager.
class Demande {
  final String id;
  final Lieu depart;
  final Lieu arrivee;
  final TypeHeure typeHeure;

  /// Heure de départ ou d'arrivée voulue, selon [typeHeure].
  final DateTime heureSouhaitee;
  final int nbPersonnes;
  final StatutDemande statut;
  final DateTime creeLe;

  /// Identifiant de l'appareil qui a publié la demande, ou null pour une
  /// demande publiée avant cet ajout.
  final String? appareilId;

  /// Heure après laquelle la demande n'est plus proposée.
  ///
  /// Cahier d'analyse : heure souhaitée + 5 minutes.
  final DateTime expireLe;

  const Demande({
    required this.id,
    required this.depart,
    required this.arrivee,
    required this.typeHeure,
    required this.heureSouhaitee,
    required this.nbPersonnes,
    required this.statut,
    required this.creeLe,
    required this.expireLe,
    this.appareilId,
  });

  /// Convertit la demande pour l'écrire dans la base de données.
  ///
  /// Les énumérations sont stockées en texte avec `.name`.
  Map<String, Object?> toMap() => {
    'depart': depart.toMap(),
    'arrivee': arrivee.toMap(),
    'typeHeure': typeHeure.name,
    'heureSouhaitee': heureSouhaitee.toIso8601String(),
    'nbPersonnes': nbPersonnes,
    'statut': statut.name,
    'creeLe': creeLe.toIso8601String(),
    'expireLe': expireLe.toIso8601String(),
    if (appareilId != null) 'appareilId': appareilId,
  };

  /// Crée une demande à partir des données lues dans la base.
  ///
  /// Source : https://api.dart.dev/stable/dart-core/EnumByName/byName.html
  factory Demande.fromMap(String id, Map<String, Object?> map) => Demande(
    id: id,
    depart: Lieu.fromMap(Map<Object?, Object?>.from(map['depart'] as Map)),
    arrivee: Lieu.fromMap(Map<Object?, Object?>.from(map['arrivee'] as Map)),
    typeHeure: TypeHeure.values.byName(map['typeHeure'] as String),
    heureSouhaitee: DateTime.parse(map['heureSouhaitee'] as String),
    nbPersonnes: (map['nbPersonnes'] as num).toInt(),
    statut: StatutDemande.values.byName(map['statut'] as String),
    creeLe: DateTime.parse(map['creeLe'] as String),
    expireLe: DateTime.parse(map['expireLe'] as String),
    appareilId: map['appareilId'] as String?,
  );
}
