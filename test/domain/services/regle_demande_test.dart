import 'package:flutter_test/flutter_test.dart';
import 'package:wigo/domain/models/demande.dart';
import 'package:wigo/domain/models/lieu.dart';
import 'package:wigo/domain/services/regle_demande.dart';

void main() {
  const a = Lieu(libelle: 'A', lat: 46.05, lng: -71.96);
  const b = Lieu(libelle: 'B', lat: 46.81, lng: -71.21);
  const c = Lieu(libelle: 'C', lat: 46.22, lng: -71.77);
  final heure = DateTime(2026, 12, 8, 9, 30);

  Demande demande(
    String id, {
    Lieu depart = a,
    DateTime? heureSouhaitee,
    int nbPersonnes = 1,
    StatutDemande statut = StatutDemande.active,
  }) {
    final h = heureSouhaitee ?? heure;
    return Demande(
      id: id,
      depart: depart,
      arrivee: b,
      typeHeure: TypeHeure.depart,
      heureSouhaitee: h,
      nbPersonnes: nbPersonnes,
      statut: statut,
      creeLe: DateTime(2026, 12, 8, 8),
      expireLe: h.add(const Duration(minutes: 5)),
    );
  }

  test('même demande active : doublon', () {
    expect(RegleDemande.doublon([demande('D1')], demande(''))?.id, 'D1');
  });

  test('départ différent : pas un doublon', () {
    expect(RegleDemande.doublon([demande('D1')], demande('', depart: c)), isNull);
  });

  test('autre heure ou autre nombre de personnes : pas un doublon', () {
    final existantes = [demande('D1')];
    expect(
      RegleDemande.doublon(
        existantes,
        demande('', heureSouhaitee: heure.add(const Duration(minutes: 1))),
      ),
      isNull,
    );
    expect(RegleDemande.doublon(existantes, demande('', nbPersonnes: 2)), isNull);
  });

  test('demande identique déjà acceptée : pas un doublon', () {
    final jumelee = demande('D1', statut: StatutDemande.jumelee);
    expect(RegleDemande.doublon([jumelee], demande('')), isNull);
  });

  test('seule une demande active est supprimable', () {
    expect(RegleDemande.supprimable(demande('D1')), isTrue);
    expect(
      RegleDemande.supprimable(demande('D2', statut: StatutDemande.jumelee)),
      isFalse,
    );
  });
}
