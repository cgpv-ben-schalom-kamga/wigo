import 'package:flutter_test/flutter_test.dart';
import 'package:wigo/domain/models/lieu.dart';
import 'package:wigo/domain/models/trajet.dart';
import 'package:wigo/domain/services/regle_trajet.dart';

void main() {
  const a = Lieu(libelle: 'A', lat: 46.05, lng: -71.96);
  const b = Lieu(libelle: 'B', lat: 46.81, lng: -71.21);

  Trajet trajet(
    String id,
    DateTime dateHeure, {
    StatutTrajet statut = StatutTrajet.planifie,
    bool avecPassager = false,
  }) =>
      Trajet(
        id: id,
        depart: a,
        arrivee: b,
        dateHeure: dateHeure,
        placesDisponibles: 3,
        statut: statut,
        passagersAcceptes: [
          if (avecPassager)
            const PassagerAccepte(demandeId: 'D', depart: a, arrivee: b, nbPersonnes: 1),
        ],
      );

  final huitH = DateTime(2026, 11, 25, 8, 30);

  group('RegleTrajet.conflitHoraire', () {
    test('même jour, même heure:minute : conflit', () {
      final c = RegleTrajet.conflitHoraire([trajet('T1', huitH)], huitH);
      expect(c?.id, 'T1');
    });

    test('une minute d\'écart : pas de conflit', () {
      final c = RegleTrajet.conflitHoraire(
        [trajet('T1', huitH)],
        huitH.add(const Duration(minutes: 1)),
      );
      expect(c, isNull);
    });

    test('même heure, autre jour : pas de conflit', () {
      final c = RegleTrajet.conflitHoraire(
        [trajet('T1', huitH)],
        huitH.add(const Duration(days: 1)),
      );
      expect(c, isNull);
    });

    test('trajet terminé ignoré', () {
      final c = RegleTrajet.conflitHoraire(
        [trajet('T1', huitH, statut: StatutTrajet.termine)],
        huitH,
      );
      expect(c, isNull);
    });

    test('trajet en cours compte', () {
      final c = RegleTrajet.conflitHoraire(
        [trajet('T1', huitH, statut: StatutTrajet.enCours)],
        huitH,
      );
      expect(c?.id, 'T1');
    });

    test('le trajet modifié lui-même est ignoré', () {
      final c = RegleTrajet.conflitHoraire(
        [trajet('T1', huitH)],
        huitH,
        saufId: 'T1',
      );
      expect(c, isNull);
    });
  });

  group('RegleTrajet.modifiable', () {
    test('planifié sans passager : tout modifiable', () {
      final t = trajet('T', huitH);
      expect(RegleTrajet.modifiable(t), isTrue);
      expect(RegleTrajet.itineraireModifiable(t), isTrue);
    });

    test('planifié avec passager : itinéraire bloqué', () {
      final t = trajet('T', huitH, avecPassager: true);
      expect(RegleTrajet.modifiable(t), isTrue);
      expect(RegleTrajet.itineraireModifiable(t), isFalse);
    });

    test('en cours : plus modifiable', () {
      final t = trajet('T', huitH, statut: StatutTrajet.enCours);
      expect(RegleTrajet.modifiable(t), isFalse);
    });
  });
}
