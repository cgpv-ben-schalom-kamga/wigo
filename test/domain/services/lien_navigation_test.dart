import 'package:flutter_test/flutter_test.dart';
import 'package:wigo/domain/models/lieu.dart';
import 'package:wigo/domain/models/trajet.dart';
import 'package:wigo/domain/services/lien_navigation.dart';

void main() {
  const depart = Lieu(libelle: 'Départ', lat: 46.0, lng: -71.0);
  const arrivee = Lieu(libelle: 'Arrivée', lat: 46.9, lng: -71.9);
  Lieu lieu(double v) => Lieu(libelle: '$v', lat: v, lng: -v);

  PassagerAccepte passager(String id, double r, double d, EtatPassager etat) =>
      PassagerAccepte(
        demandeId: id,
        depart: lieu(r),
        arrivee: lieu(d),
        nbPersonnes: 1,
        etat: etat,
      );

  Trajet trajet(List<PassagerAccepte> p) => Trajet(
    id: 'T',
    depart: depart,
    arrivee: arrivee,
    dateHeure: DateTime(2026, 11, 25, 8),
    placesDisponibles: 3,
    passagersAcceptes: p,
  );

  test('sans passager : pas d\'arrêt, destination = arrivée', () {
    final uri = LienNavigation.googleMaps(trajet(const []));
    expect(uri.host, 'www.google.com');
    expect(uri.queryParameters['api'], '1');
    expect(uri.queryParameters['destination'], '46.9,-71.9');
    expect(uri.queryParameters.containsKey('waypoints'), isFalse);
    expect(uri.queryParameters['dir_action'], 'navigate');
  });

  test('arrêts dans l\'ordre de Wigo selon l\'état des passagers', () {
    final t = trajet([
      passager('A', 1, 2, EtatPassager.depose), // plus rien
      passager('B', 3, 4, EtatPassager.aBord), // seulement sa dépose
      passager('C', 5, 6, EtatPassager.enAttente), // ramassage puis dépose
    ]);
    expect(
      LienNavigation.googleMaps(t).queryParameters['waypoints'],
      '4.0,-4.0|5.0,-5.0|6.0,-6.0',
    );
  });

  test('le séparateur | est encodé dans l\'URL', () {
    final t = trajet([passager('C', 5, 6, EtatPassager.enAttente)]);
    expect(LienNavigation.googleMaps(t).toString(), contains('%7C'));
  });

  test('au plus 9 arrêts', () {
    final t = trajet([
      for (var i = 0; i < 6; i++)
        passager('P$i', i * 2 + 1.0, i * 2 + 2.0, EtatPassager.enAttente),
    ]);
    final arrets =
        LienNavigation.googleMaps(t).queryParameters['waypoints']!.split('|');
    expect(arrets.length, LienNavigation.maxArrets);
  });
}
