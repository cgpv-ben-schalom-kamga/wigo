import 'lieu.dart';

enum TypeHeure {
  depart,
  arrivee
}

enum StatutDemande {
  active,
  jumelee,
  expiree,
  annulee
}

class Demande {
  final String id;
  final Lieu depart;
  final Lieu arrivee;
  final TypeHeure typeHeure;

  final DateTime heureSouhaitee;
  final int nbPersonnes;
  final StatutDemande statut;
  final DateTime creeLe;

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
  });

  Map<String, Object?> toMap() => {
    'depart': depart.toMap(),
    'arrivee': arrivee.toMap(),
    'typeHeure': typeHeure.name,
    'heureSouhaitee': heureSouhaitee.toIso8601String(),
    'nbPersonnes': nbPersonnes,
    'statut': statut.name,
    'creeLe': creeLe.toIso8601String(),
    'expireLe': expireLe.toIso8601String(),
  };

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
  );
}
