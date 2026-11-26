import 'package:flutter_test/flutter_test.dart';
import 'package:wigo/domain/models/trajet.dart';
import 'package:wigo/domain/services/regle_confirmation.dart';

void main() {
  group('RegleConfirmation.avance', () {
    test('en attente → à bord : avance', () {
      expect(RegleConfirmation.avance(EtatPassager.enAttente, EtatPassager.aBord), isTrue);
    });
    test('à bord → déposé : avance', () {
      expect(RegleConfirmation.avance(EtatPassager.aBord, EtatPassager.depose), isTrue);
    });
    test('déposé → à bord : refusé (pas de retour)', () {
      expect(RegleConfirmation.avance(EtatPassager.depose, EtatPassager.aBord), isFalse);
    });
    test('même état : refusé (déjà confirmé)', () {
      expect(RegleConfirmation.avance(EtatPassager.aBord, EtatPassager.aBord), isFalse);
    });
  });

  test('suivant', () {
    expect(RegleConfirmation.suivant(EtatPassager.enAttente), EtatPassager.aBord);
    expect(RegleConfirmation.suivant(EtatPassager.aBord), EtatPassager.depose);
    expect(RegleConfirmation.suivant(EtatPassager.depose), isNull);
  });

  group('RegleConfirmation.confirmationPassagerValide', () {
    test('à 40 m du chauffeur : acceptée', () {
      expect(RegleConfirmation.confirmationPassagerValide(40), isTrue);
    });
    test('à 2 km du chauffeur : refusée', () {
      expect(RegleConfirmation.confirmationPassagerValide(2000), isFalse);
    });
  });

  group('RegleConfirmation.arreteAuPoint', () {
    final maintenant = DateTime(2026, 11, 25, 8, 0, 0);

    test('à 40 m, immobile depuis 35 s : arrêté', () {
      expect(
        RegleConfirmation.arreteAuPoint(
          distanceAuPointM: 40,
          derniereMaj: maintenant.subtract(const Duration(seconds: 35)),
          maintenant: maintenant,
        ),
        isTrue,
      );
    });
    test('à 40 m, a bougé il y a 10 s (feu rouge, passage) : pas encore', () {
      expect(
        RegleConfirmation.arreteAuPoint(
          distanceAuPointM: 40,
          derniereMaj: maintenant.subtract(const Duration(seconds: 10)),
          maintenant: maintenant,
        ),
        isFalse,
      );
    });
    test('immobile depuis 2 min mais à 400 m : pas au point', () {
      expect(
        RegleConfirmation.arreteAuPoint(
          distanceAuPointM: 400,
          derniereMaj: maintenant.subtract(const Duration(minutes: 2)),
          maintenant: maintenant,
        ),
        isFalse,
      );
    });
  });
}
