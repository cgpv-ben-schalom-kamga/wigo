import 'package:flutter_test/flutter_test.dart';
import 'package:wigo/domain/models/lieu.dart';
import 'package:wigo/domain/models/trajet.dart';
import 'package:wigo/domain/services/calcul_itineraire.dart';
import 'package:wigo/domain/services/ordre_arrets.dart';

/// Itinéraire factice : la durée entre deux points est la distance sur une
/// ligne droite, où chaque point est placé selon sa latitude.
class FauxItineraireLigne implements CalculItineraire {
  FauxItineraireLigne({this.echoue = false});

  final bool echoue;

  @override
  Future<List<List<int?>>> matriceDurees(List<Lieu> points) async {
    if (echoue) throw Exception('réseau');
    return [
      for (final a in points)
        [for (final b in points) ((a.lat - b.lat).abs() * 100).round()],
    ];
  }

  @override
  Future<List<int>> dureesSegments(List<Lieu> points) async =>
      throw UnimplementedError();

  @override
  Future<List<({double lat, double lng})>> traceRoute(List<Lieu> points) async =>
      throw UnimplementedError();
}

void main() {
  // Tout est sur une ligne : départ à 0, arrivée à 10.
  Lieu lieu(double x) => Lieu(libelle: '$x', lat: x, lng: 0);

  PassagerAccepte passager(
    String id,
    double ramassage,
    double depose, [
    EtatPassager etat = EtatPassager.enAttente,
  ]) =>
      PassagerAccepte(
        demandeId: id,
        depart: lieu(ramassage),
        arrivee: lieu(depose),
        nbPersonnes: 1,
        etat: etat,
      );

  Trajet trajet(List<PassagerAccepte> p) => Trajet(
    id: 'T',
    depart: lieu(0),
    arrivee: lieu(10),
    dateHeure: DateTime(2026, 12, 8, 9),
    placesDisponibles: 3,
    passagersAcceptes: p,
  );

  test('cas du test réel : les deux ramassages avant les déposes', () async {
    // P1 : ramassé à 1, déposé à 9.5 (près de l'arrivée).
    // P2 : ramassé à 2, déposé à 8.
    // L'ordre d'acceptation (r1, d1, r2, d2) ferait un aller-retour.
    final t = trajet([passager('P1', 1, 9.5), passager('P2', 2, 8)]);
    final ordre = await OrdreArrets(FauxItineraireLigne()).calculer(t);
    expect(ordre, ['r:P1', 'r:P2', 'd:P2', 'd:P1']);
  });

  test('un passager est toujours ramassé avant d\'être déposé', () async {
    // Le dépôt de P1 est plus proche du départ que son ramassage.
    final t = trajet([passager('P1', 6, 3), passager('P2', 1, 2)]);
    final ordre = await OrdreArrets(FauxItineraireLigne()).calculer(t);
    expect(ordre.indexOf('r:P1'), lessThan(ordre.indexOf('d:P1')));
    expect(ordre.indexOf('r:P2'), lessThan(ordre.indexOf('d:P2')));
  });

  test('un passager déjà à bord garde son ramassage au début', () async {
    final t = trajet([
      passager('P1', 5, 9, EtatPassager.aBord),
      passager('P2', 1, 2),
    ]);
    final ordre = await OrdreArrets(FauxItineraireLigne()).calculer(t);
    expect(ordre.first, 'r:P1');
    expect(ordre.indexOf('r:P2'), lessThan(ordre.indexOf('d:P2')));
  });

  test('erreur réseau : l\'ordre actuel est gardé', () async {
    final t = trajet([passager('P1', 1, 9.5), passager('P2', 2, 8)]);
    final ordre = await OrdreArrets(FauxItineraireLigne(echoue: true)).calculer(t);
    expect(ordre, ['r:P1', 'd:P1', 'r:P2', 'd:P2']);
  });

  test('l\'ordre enregistré est suivi par pointsItineraire', () {
    final t = trajet([passager('P1', 1, 9.5), passager('P2', 2, 8)])
        .copyWith(ordreArrets: ['r:P1', 'r:P2', 'd:P2', 'd:P1']);
    expect(
      t.pointsItineraire.map((l) => l.lat),
      [0, 1, 2, 8, 9.5, 10],
    );
  });

  test('un passager absent de l\'ordre enregistré est ajouté à la fin', () {
    final t = trajet([passager('P1', 1, 9.5), passager('P2', 2, 8)])
        .copyWith(ordreArrets: ['r:P1', 'd:P1']);
    expect(
      t.arrets.map((a) => a.cle),
      ['r:P1', 'd:P1', 'r:P2', 'd:P2'],
    );
  });
}
