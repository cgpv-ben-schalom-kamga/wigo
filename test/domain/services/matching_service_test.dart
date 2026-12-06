import 'package:flutter_test/flutter_test.dart';
import 'package:wigo/domain/models/correspondance.dart';
import 'package:wigo/domain/models/demande.dart';
import 'package:wigo/domain/models/lieu.dart';
import 'package:wigo/domain/models/trajet.dart';
import 'package:wigo/domain/services/calcul_itineraire.dart';
import 'package:wigo/domain/services/matching_service.dart';

/// Itinéraire factice : durées choisies à l'avance, sans réseau.
///
/// Un appel à 2 points = trajet direct du conducteur ; un appel à 4 points =
/// `départ → ramassage → dépose → arrivée`, dont les durées dépendent du
/// libellé du point de ramassage (pour distinguer les demandes).
class FauxItineraire implements CalculItineraire {
  FauxItineraire({
    this.direct = const [3600],
    this.parRamassage = const {},
    this.echouePour = const {},
  });

  final List<int> direct;
  final Map<String, List<int>> parRamassage;
  final Set<String> echouePour;
  int appels = 0;

  @override
  Future<List<int>> dureesSegments(List<Lieu> points) async {
    appels++;
    if (points.length == 2) return direct;
    final cle = points[1].libelle;
    if (echouePour.contains(cle)) throw Exception('routage impossible');
    return parRamassage[cle] ?? const [600, 2400, 600];
  }

  @override
  Future<List<List<int?>>> matriceDurees(List<Lieu> points) async =>
      throw UnimplementedError();

  @override
  Future<List<({double lat, double lng})>> traceRoute(List<Lieu> points) async =>
      throw UnimplementedError();
}

void main() {
  // Conducteur : A → B à 8 h 00, trajet direct de 60 min (3600 s).
  const a = Lieu(libelle: 'A', lat: 46.05, lng: -71.96);
  const b = Lieu(libelle: 'B', lat: 46.80, lng: -71.20);
  const q = Lieu(libelle: 'Q', lat: 46.60, lng: -71.40); // dépose passager
  final depart = DateTime(2026, 11, 20, 8, 0);
  final maintenant = DateTime(2026, 11, 20, 7, 0);

  Lieu ramassage(String nom) => Lieu(libelle: nom, lat: 46.20, lng: -71.80);

  Trajet trajet({int places = 3}) => Trajet(
    id: 't1',
    depart: a,
    arrivee: b,
    dateHeure: depart,
    placesDisponibles: places,
  );

  Demande demande({
    String id = 'd',
    required DateTime souhaitee,
    TypeHeure type = TypeHeure.depart,
    int nb = 1,
    StatutDemande statut = StatutDemande.active,
    DateTime? creeLe,
    DateTime? expireLe,
    String pointRamassage = 'P',
  }) => Demande(
    id: id,
    depart: ramassage(pointRamassage),
    arrivee: q,
    typeHeure: type,
    heureSouhaitee: souhaitee,
    nbPersonnes: nb,
    statut: statut,
    creeLe: creeLe ?? DateTime(2026, 11, 19, 12, 0),
    expireLe: expireLe ?? souhaitee.add(const Duration(minutes: 5)),
  );

  DateTime h(int heure, int minute, [int seconde = 0]) =>
      DateTime(2026, 11, 20, heure, minute, seconde);

  group('MatchingService — filtre préalable (sans réseau)', () {
    test('exclut une demande non active', () async {
      final faux = FauxItineraire();
      final res = await MatchingService(faux).pourTrajet(trajet(), [
        demande(souhaitee: h(8, 10), statut: StatutDemande.annulee),
      ], maintenant: maintenant);
      expect(res, isEmpty);
      expect(faux.appels, 0);
    });

    test('exclut une demande expirée', () async {
      final faux = FauxItineraire();
      final res = await MatchingService(faux).pourTrajet(trajet(), [
        demande(souhaitee: h(8, 10), expireLe: h(6, 0)),
      ], maintenant: maintenant);
      expect(res, isEmpty);
      expect(faux.appels, 0);
    });

    test('exclut une demande avec plus de personnes que de places', () async {
      final faux = FauxItineraire();
      final res = await MatchingService(faux).pourTrajet(trajet(places: 2), [
        demande(souhaitee: h(8, 10), nb: 3),
      ], maintenant: maintenant);
      expect(res, isEmpty);
      expect(faux.appels, 0);
    });

    test(
      'exclut une heure souhaitée antérieure au départ au-delà de la tolérance',
      () async {
        final faux = FauxItineraire();
        // Départ 8 h 00, tolérance 15 min : 7 h 40 est trop tôt.
        final res = await MatchingService(faux).pourTrajet(trajet(), [
          demande(souhaitee: h(7, 40)),
        ], maintenant: maintenant);
        expect(res, isEmpty);
        expect(faux.appels, 0);
      },
    );
  });

  group('MatchingService — mesures', () {
    test('S1 : passager sur la route, à l\'heure → écart 0, détour 0, vert',
        () async {
      final faux = FauxItineraire();
      final res = await MatchingService(faux).pourTrajet(trajet(), [
        demande(souhaitee: h(8, 10)),
      ], maintenant: maintenant);
      expect(res, hasLength(1));
      expect(res.single.ecartMin, 0);
      expect(res.single.detourMin, 0);
      expect(res.single.couleur, CouleurDetour.vert);
      expect(res.single.trancheEcart, 0);
    });

    test('S2 : détour de 10 min → orange', () async {
      final faux = FauxItineraire(
        parRamassage: {
          'P': [900, 2400, 900],
        },
      );
      final res = await MatchingService(faux).pourTrajet(trajet(), [
        demande(souhaitee: h(8, 15)),
      ], maintenant: maintenant);
      expect(res.single.detourMin, 10);
      expect(res.single.ecartMin, 0);
      expect(res.single.couleur, CouleurDetour.orange);
    });

    test('S3 : détour de 20 min → rouge, mais encore retenu', () async {
      final faux = FauxItineraire(
        parRamassage: {
          'P': [1200, 2400, 1200],
        },
      );
      final res = await MatchingService(faux).pourTrajet(trajet(), [
        demande(souhaitee: h(8, 20)),
      ], maintenant: maintenant);
      expect(res.single.detourMin, 20);
      expect(res.single.couleur, CouleurDetour.rouge);
    });

    test('S4 : détour de 30 min → rejeté', () async {
      final faux = FauxItineraire(
        parRamassage: {
          'P': [1500, 2400, 1500],
        },
      );
      final res = await MatchingService(faux).pourTrajet(trajet(), [
        demande(souhaitee: h(8, 25)),
      ], maintenant: maintenant);
      expect(res, isEmpty);
    });

    test('S5 : écart de 30 min → rejeté', () async {
      final res = await MatchingService(FauxItineraire()).pourTrajet(
        trajet(),
        [demande(souhaitee: h(8, 40))],
        maintenant: maintenant,
      );
      expect(res, isEmpty);
    });

    test('S6 : une demande « arrivée » se compare à l\'heure de dépose',
        () async {
      // Ramassage 8 h 10, dépose 8 h 50 : arrivée souhaitée 8 h 50 → écart 0.
      final res = await MatchingService(FauxItineraire()).pourTrajet(
        trajet(),
        [demande(souhaitee: h(8, 50), type: TypeHeure.arrivee)],
        maintenant: maintenant,
      );
      expect(res.single.ecartMin, 0);
      expect(res.single.deposeEstimee, h(8, 50));
    });

    test('S16 : un détour négatif compte pour zéro', () async {
      final faux = FauxItineraire(
        parRamassage: {
          'P': [500, 2400, 500],
        },
      );
      final res = await MatchingService(faux).pourTrajet(trajet(), [
        demande(souhaitee: h(8, 8, 20)),
      ], maintenant: maintenant);
      expect(res.single.detourMin, 0);
      expect(res.single.ecartMin, 0);
    });

    test('S18 : l\'écart est arrondi à la minute (5 min 30 → 6, tranche 1)',
        () async {
      final res = await MatchingService(FauxItineraire()).pourTrajet(
        trajet(),
        [demande(souhaitee: h(8, 15, 30))],
        maintenant: maintenant,
      );
      expect(res.single.ecartMin, 6);
      expect(res.single.trancheEcart, 1);
    });

    test('calcule les heures estimées de ramassage et de dépose', () async {
      final res = await MatchingService(FauxItineraire()).pourTrajet(
        trajet(),
        [demande(souhaitee: h(8, 10))],
        maintenant: maintenant,
      );
      expect(res.single.ramassageEstime, h(8, 10));
      expect(res.single.deposeEstimee, h(8, 50));
    });
  });

  group('MatchingService — tri', () {
    List<String> ids(List<Correspondance> l) =>
        l.map((c) => c.demande.id).toList();

    test('la tranche d\'écart prime sur le détour', () async {
      final faux = FauxItineraire(
        parRamassage: {
          'PX': [600, 2400, 600], // détour 0
          'PY': [900, 2400, 900], // détour 10
        },
      );
      final res = await MatchingService(faux).pourTrajet(trajet(), [
        demande(id: 'X', pointRamassage: 'PX', souhaitee: h(8, 22)), // écart 12
        demande(id: 'Y', pointRamassage: 'PY', souhaitee: h(8, 12)), // écart 3
      ], maintenant: maintenant);
      expect(ids(res), ['Y', 'X']);
    });

    test('à tranche égale, le plus petit détour passe devant', () async {
      final faux = FauxItineraire(
        parRamassage: {
          'PX': [840, 2400, 840], // détour 8
          'PY': [660, 2400, 660], // détour 2
        },
      );
      final res = await MatchingService(faux).pourTrajet(trajet(), [
        demande(id: 'X', pointRamassage: 'PX', souhaitee: h(8, 16)), // écart 2
        demande(id: 'Y', pointRamassage: 'PY', souhaitee: h(8, 15)), // écart 4
      ], maintenant: maintenant);
      expect(ids(res), ['Y', 'X']);
    });

    test('à tranche et détour égaux, l\'écart exact départage', () async {
      final res = await MatchingService(FauxItineraire()).pourTrajet(trajet(), [
        demande(id: 'X', pointRamassage: 'PX', souhaitee: h(8, 14)), // écart 4
        demande(id: 'Y', pointRamassage: 'PY', souhaitee: h(8, 12)), // écart 2
      ], maintenant: maintenant);
      expect(ids(res), ['Y', 'X']);
    });

    test('tout égal : la demande publiée en premier passe devant', () async {
      final res = await MatchingService(FauxItineraire()).pourTrajet(trajet(), [
        demande(
          id: 'X',
          pointRamassage: 'PX',
          souhaitee: h(8, 10),
          creeLe: DateTime(2026, 11, 19, 10, 0),
        ),
        demande(
          id: 'Y',
          pointRamassage: 'PY',
          souhaitee: h(8, 10),
          creeLe: DateTime(2026, 11, 19, 9, 0),
        ),
      ], maintenant: maintenant);
      expect(ids(res), ['Y', 'X']);
    });
  });

  group('MatchingService — robustesse', () {
    test('une demande dont l\'itinéraire échoue est ignorée, pas les autres',
        () async {
      final faux = FauxItineraire(echouePour: {'PX'});
      final res = await MatchingService(faux).pourTrajet(trajet(), [
        demande(id: 'X', pointRamassage: 'PX', souhaitee: h(8, 10)),
        demande(id: 'Y', pointRamassage: 'PY', souhaitee: h(8, 10)),
      ], maintenant: maintenant);
      expect(res.map((c) => c.demande.id).toList(), ['Y']);
    });

    test('le trajet direct n\'est calculé qu\'une seule fois', () async {
      final faux = FauxItineraire();
      await MatchingService(faux).pourTrajet(trajet(), [
        demande(id: '1', pointRamassage: 'P1', souhaitee: h(8, 10)),
        demande(id: '2', pointRamassage: 'P2', souhaitee: h(8, 10)),
        demande(id: '3', pointRamassage: 'P3', souhaitee: h(8, 10)),
      ], maintenant: maintenant);
      // 1 appel direct + 1 par demande.
      expect(faux.appels, 4);
    });

    test('respecte des seuils personnalisés', () async {
      final faux = FauxItineraire(
        parRamassage: {
          'P': [900, 2400, 900], // détour 10
        },
      );
      final service = MatchingService(
        faux,
        parametres: const ParametresMatching(detourMaxMin: 5),
      );
      final res = await service.pourTrajet(trajet(), [
        demande(souhaitee: h(8, 15)),
      ], maintenant: maintenant);
      expect(res, isEmpty);
    });
  });

  group('Correspondance', () {
    Correspondance avec({int ecart = 0, int detour = 0}) => Correspondance(
      demande: demande(souhaitee: h(8, 10)),
      ecartMin: ecart,
      detourMin: detour,
      ramassageEstime: h(8, 10),
      deposeEstimee: h(8, 50),
    );

    test('couleur selon le détour : 0-5 vert, 6-10 orange, 11+ rouge', () {
      expect(avec(detour: 0).couleur, CouleurDetour.vert);
      expect(avec(detour: 5).couleur, CouleurDetour.vert);
      expect(avec(detour: 6).couleur, CouleurDetour.orange);
      expect(avec(detour: 10).couleur, CouleurDetour.orange);
      expect(avec(detour: 11).couleur, CouleurDetour.rouge);
    });

    test('tranche selon l\'écart : 0-5 → 0, 6-10 → 1, 11+ → 2', () {
      expect(avec(ecart: 0).trancheEcart, 0);
      expect(avec(ecart: 5).trancheEcart, 0);
      expect(avec(ecart: 6).trancheEcart, 1);
      expect(avec(ecart: 10).trancheEcart, 1);
      expect(avec(ecart: 11).trancheEcart, 2);
      expect(avec(ecart: 15).trancheEcart, 2);
    });
  });
}
