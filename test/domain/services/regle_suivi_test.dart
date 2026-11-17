import 'package:flutter_test/flutter_test.dart';
import 'package:wigo/domain/models/trajet.dart';
import 'package:wigo/domain/services/regle_suivi.dart';

void main() {
  PhaseSuivi suivante(
    PhaseSuivi actuelle,
    StatutTrajet statut, {
    EtatPassager etat = EtatPassager.enAttente,
    int? minutes,
    double? distDepose,
  }) =>
      RegleSuivi.suivante(
        actuelle: actuelle,
        statut: statut,
        etat: etat,
        minutesAuRamassage: minutes,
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

    test('chauffeur confirme « À bord » : à bord, point visible', () {
      final p = suivante(
        PhaseSuivi.approche,
        StatutTrajet.enCours,
        etat: EtatPassager.aBord,
      );
      expect(p, PhaseSuivi.aBord);
      expect(RegleSuivi.pointVisible(p), isTrue);
    });

    test('pas de confirmation, même tout près : pas à bord', () {
      final p = suivante(PhaseSuivi.approche, StatutTrajet.enCours, minutes: 0);
      expect(p, PhaseSuivi.approche);
    });

    test('chauffeur confirme « Déposé » : déposé, point caché', () {
      final p = suivante(
        PhaseSuivi.aBord,
        StatutTrajet.enCours,
        etat: EtatPassager.depose,
      );
      expect(p, PhaseSuivi.depose);
      expect(RegleSuivi.pointVisible(p), isFalse);
    });

    test('« Déposé » oublié, chauffeur à 120 m de la dépose : déposé', () {
      final p = suivante(
        PhaseSuivi.aBord,
        StatutTrajet.enCours,
        etat: EtatPassager.aBord,
        distDepose: 120,
      );
      expect(p, PhaseSuivi.depose);
    });

    test('déposé par le filet de sécurité : ne revient pas à bord', () {
      final p = suivante(
        PhaseSuivi.depose,
        StatutTrajet.enCours,
        etat: EtatPassager.aBord,
        distDepose: 900,
      );
      expect(p, PhaseSuivi.depose);
    });

    test('réouverture de l\'app pendant le trajet : état relu depuis la base', () {
      // La phase en mémoire repart à « attente », l'état vient de la base.
      final p = suivante(
        PhaseSuivi.attente,
        StatutTrajet.enCours,
        etat: EtatPassager.aBord,
      );
      expect(p, PhaseSuivi.aBord);
    });

    test('trajet terminé : terminé, point caché', () {
      final p = suivante(
        PhaseSuivi.aBord,
        StatutTrajet.termine,
        etat: EtatPassager.aBord,
      );
      expect(p, PhaseSuivi.termine);
      expect(RegleSuivi.pointVisible(p), isFalse);
    });
  });
}
