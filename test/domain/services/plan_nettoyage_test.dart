import 'package:flutter_test/flutter_test.dart';
import 'package:wigo/domain/models/demande.dart';
import 'package:wigo/domain/models/lieu.dart';
import 'package:wigo/domain/models/trajet.dart';
import 'package:wigo/domain/services/plan_nettoyage.dart';

void main() {
  const a = Lieu(libelle: 'A', lat: 46.05, lng: -71.96);
  const b = Lieu(libelle: 'B', lat: 46.81, lng: -71.21);
  final maintenant = DateTime(2026, 11, 17, 12, 0);

  Demande demande(String id, {required DateTime expireLe, StatutDemande statut = StatutDemande.active}) =>
      Demande(
        id: id,
        depart: a,
        arrivee: b,
        typeHeure: TypeHeure.depart,
        heureSouhaitee: expireLe.subtract(const Duration(minutes: 5)),
        nbPersonnes: 1,
        statut: statut,
        creeLe: DateTime(2026, 11, 17, 8),
        expireLe: expireLe,
      );

  Trajet trajet(
    String id, {
    StatutTrajet statut = StatutTrajet.planifie,
    DateTime? finLe,
    List<String> passagers = const [],
  }) =>
      Trajet(
        id: id,
        depart: a,
        arrivee: b,
        dateHeure: DateTime(2026, 11, 17, 9),
        placesDisponibles: 3,
        statut: statut,
        finLe: finLe,
        passagersAcceptes: [
          for (final p in passagers)
            PassagerAccepte(demandeId: p, depart: a, arrivee: b, nbPersonnes: 1),
        ],
      );

  test('rien à faire : plan vide', () {
    final plan = PlanNettoyage.calculer(
      demandes: [demande('D1', expireLe: maintenant.add(const Duration(hours: 1)))],
      trajets: [trajet('T1')],
      maintenant: maintenant,
    );
    expect(plan.vide, isTrue);
  });

  test('demande expirée et libre : supprimée', () {
    final plan = PlanNettoyage.calculer(
      demandes: [
        demande('EXP', expireLe: maintenant.subtract(const Duration(minutes: 1))),
        demande('OK', expireLe: maintenant.add(const Duration(minutes: 1))),
      ],
      trajets: const [],
      maintenant: maintenant,
    );
    expect(plan.demandes, ['EXP']);
  });

  test('demande expirée mais liée à un trajet existant : gardée', () {
    final plan = PlanNettoyage.calculer(
      demandes: [
        demande(
          'J',
          expireLe: maintenant.subtract(const Duration(hours: 1)),
          statut: StatutDemande.jumelee,
        ),
      ],
      trajets: [trajet('T1', statut: StatutTrajet.enCours, passagers: ['J'])],
      maintenant: maintenant,
    );
    expect(plan.demandes, isEmpty);
  });

  test('demande jumelée dont le trajet a disparu : supprimée', () {
    final plan = PlanNettoyage.calculer(
      demandes: [
        demande(
          'ORPHELINE',
          expireLe: maintenant.subtract(const Duration(hours: 1)),
          statut: StatutDemande.jumelee,
        ),
      ],
      trajets: const [],
      maintenant: maintenant,
    );
    expect(plan.demandes, ['ORPHELINE']);
  });

  test('trajet terminé depuis 10 min : gardé (lien encore lisible)', () {
    final plan = PlanNettoyage.calculer(
      demandes: const [],
      trajets: [
        trajet('T', statut: StatutTrajet.termine, finLe: maintenant.subtract(const Duration(minutes: 10))),
      ],
      maintenant: maintenant,
    );
    expect(plan.trajets, isEmpty);
  });

  test('trajet terminé depuis 16 min : archivé', () {
    final plan = PlanNettoyage.calculer(
      demandes: const [],
      trajets: [
        trajet('T', statut: StatutTrajet.termine, finLe: maintenant.subtract(const Duration(minutes: 16))),
        trajet('EN_COURS', statut: StatutTrajet.enCours),
      ],
      maintenant: maintenant,
    );
    expect(plan.trajets.map((t) => t.id), ['T']);
  });
}
