import 'package:flutter_test/flutter_test.dart';
import 'package:wigo/domain/models/trajet.dart';
import 'package:wigo/domain/services/regle_suivi.dart';

void main() {
  PhaseSuivi suivante(
    PhaseSuivi actuelle,
    StatutTrajet statut, {
    int? minutes,
    double? distRamassage,
    double? distDepose,
  }) =>
      RegleSuivi.suivante(
        actuelle: actuelle,
        statut: statut,
        minutesAuRamassage: minutes,
        distanceRamassageM: distRamassage,
        distanceDeposeM: distDepose,
      );

  group('RegleSuivi.suivante', () {
    test('trajet planifié : attente, point caché', () {
      final p = suivante(PhaseSuivi.enRoute, StatutTrajet.planifie);
      expect(p, PhaseSuivi.attente);
      expect(RegleSuivi.pointVisible(p), isFalse);
    });

    test('démarré et loin (12 min) : en route, point caché', () {
      final p = suivante(PhaseSuivi.attente, StatutTrajet.enCours, minutes: 12);
      expect(p, PhaseSuivi.enRoute);
      expect(RegleSuivi.pointVisible(p), isFalse);
    });

    test('à 5 min du ramassage : approche, point visible', () {
      final p = suivante(PhaseSuivi.enRoute, StatutTrajet.enCours, minutes: 5);
      expect(p, PhaseSuivi.approche);
      expect(RegleSuivi.pointVisible(p), isTrue);
    });

    test("en approche, l'estimation remonte à 7 min : reste en approche", () {
      final p = suivante(PhaseSuivi.approche, StatutTrajet.enCours, minutes: 7);
      expect(p, PhaseSuivi.approche);
    });

    test('à 80 m du ramassage : à bord, point visible', () {
      final p = suivante(
        PhaseSuivi.approche,
        StatutTrajet.enCours,
        distRamassage: 80,
      );
      expect(p, PhaseSuivi.aBord);
      expect(RegleSuivi.pointVisible(p), isTrue);
    });

    test('à bord, à 120 m de la dépose : déposé, point caché', () {
      final p = suivante(PhaseSuivi.aBord, StatutTrajet.enCours, distDepose: 120);
      expect(p, PhaseSuivi.depose);
      expect(RegleSuivi.pointVisible(p), isFalse);
    });

    test('déposé : ne revient pas en arrière', () {
      final p = suivante(
        PhaseSuivi.depose,
        StatutTrajet.enCours,
        minutes: 2,
        distRamassage: 10,
      );
      expect(p, PhaseSuivi.depose);
    });

    test('trajet terminé : terminé, point caché', () {
      final p = suivante(PhaseSuivi.aBord, StatutTrajet.termine);
      expect(p, PhaseSuivi.termine);
      expect(RegleSuivi.pointVisible(p), isFalse);
    });
  });
}
