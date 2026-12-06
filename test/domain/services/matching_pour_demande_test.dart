import 'package:flutter_test/flutter_test.dart';
import 'package:wigo/domain/models/correspondance.dart';
import 'package:wigo/domain/models/demande.dart';
import 'package:wigo/domain/models/lieu.dart';
import 'package:wigo/domain/models/trajet.dart';
import 'package:wigo/domain/services/calcul_itineraire.dart';
import 'package:wigo/domain/services/matching_service.dart';

/// Itinéraire factice côté passager : durées choisies selon le libellé du
/// DÉPART DU TRAJET (points.first), pour distinguer les trajets entre eux.
class FauxItineraireTrajet implements CalculItineraire {
  FauxItineraireTrajet({
    this.direct = const {},
    this.segments = const {},
    this.echouePour = const {},
  });

  final Map<String, List<int>> direct; // clé = libellé départ du trajet
  final Map<String, List<int>> segments; // clé = libellé départ du trajet
  final Set<String> echouePour;

  @override
  Future<List<int>> dureesSegments(List<Lieu> points) async {
    final cle = points.first.libelle;
    if (echouePour.contains(cle)) throw Exception('routage impossible');
    if (points.length == 2) return direct[cle] ?? const [3600];
    return segments[cle] ?? const [600, 2400, 600];
  }

  @override
  Future<List<List<int?>>> matriceDurees(List<Lieu> points) async =>
      throw UnimplementedError();

  @override
  Future<List<({double lat, double lng})>> traceRoute(List<Lieu> points) async =>
      throw UnimplementedError();
}

void main() {
  const q = Lieu(libelle: 'Q', lat: 46.60, lng: -71.40);
  const pass = Lieu(libelle: 'P', lat: 46.20, lng: -71.80);
  final depart = DateTime(2026, 11, 20, 8, 0);

  Lieu depT(String nom) => Lieu(libelle: nom, lat: 46.05, lng: -71.96);
  Lieu arrT(String nom) => Lieu(libelle: '$nom-arr', lat: 46.80, lng: -71.20);

  Trajet trajet(String nom, {int places = 3, DateTime? quand}) => Trajet(
    id: nom,
    depart: depT(nom),
    arrivee: arrT(nom),
    dateHeure: quand ?? depart,
    placesDisponibles: places,
  );

  Demande demande({
    required DateTime souhaitee,
    TypeHeure type = TypeHeure.depart,
    int nb = 1,
  }) => Demande(
    id: 'd',
    depart: pass,
    arrivee: q,
    typeHeure: type,
    heureSouhaitee: souhaitee,
    nbPersonnes: nb,
    statut: StatutDemande.active,
    creeLe: DateTime(2026, 11, 19, 12, 0),
    expireLe: souhaitee.add(const Duration(minutes: 5)),
  );

  DateTime h(int heure, int minute, [int s = 0]) =>
      DateTime(2026, 11, 20, heure, minute, s);

  List<String> ids(List<CorrespondanceTrajet> l) =>
      l.map((c) => c.trajet.id).toList();

  group('MatchingService.pourDemande — filtre', () {
    test('exclut un trajet sans assez de places', () async {
      final res = await MatchingService(FauxItineraireTrajet()).pourDemande(
        demande(souhaitee: h(8, 10), nb: 4),
        [trajet('A', places: 2)],
      );
      expect(res, isEmpty);
    });

    test('exclut un trajet dont le départ est trop après l\'heure souhaitée',
        () async {
      // Souhait 8 h 10, trajet part à 8 h 40 : écart > 15 min garanti, filtré.
      final res = await MatchingService(FauxItineraireTrajet()).pourDemande(
        demande(souhaitee: h(8, 10)),
        [trajet('A', quand: h(8, 40))],
      );
      expect(res, isEmpty);
    });
  });

  group('MatchingService.pourDemande — mesures', () {
    test('S1 : à l\'heure, sur la route → écart 0, détour 0, vert', () async {
      final res = await MatchingService(FauxItineraireTrajet()).pourDemande(
        demande(souhaitee: h(8, 10)),
        [trajet('A')],
      );
      expect(res.single.ecartMin, 0);
      expect(res.single.detourMin, 0);
      expect(res.single.couleur, CouleurDetour.vert);
    });

    test('détour 20 retenu, 30 rejeté', () async {
      final faux = FauxItineraireTrajet(
        segments: {
          'OK': [1200, 2400, 1200], // détour 20
          'NON': [1500, 2400, 1500], // détour 30
        },
      );
      final res = await MatchingService(faux).pourDemande(
        demande(souhaitee: h(8, 20)),
        [trajet('OK'), trajet('NON')],
      );
      expect(ids(res), ['OK']);
      expect(res.single.detourMin, 20);
      expect(res.single.couleur, CouleurDetour.rouge);
    });

    test('demande « arrivée » : écart mesuré à la dépose', () async {
      final res = await MatchingService(FauxItineraireTrajet()).pourDemande(
        demande(souhaitee: h(8, 50), type: TypeHeure.arrivee),
        [trajet('A')],
      );
      expect(res.single.ecartMin, 0);
      expect(res.single.deposeEstimee, h(8, 50));
    });
  });

  group('MatchingService.pourDemande — tri et robustesse', () {
    test('tranche d\'écart prime sur le détour', () async {
      // Un seul souhait (8 h 15) confronté à deux trajets partant a 8 h 00.
      // Y : ramassage 8 h 15 -> écart 0 (tranche 0), détour 10 (orange).
      // X : ramassage 8 h 27 -> écart 12 (tranche 2), détour 0.
      // La tranche prime : Y passe devant malgré son détour plus grand.
      final faux = FauxItineraireTrajet(
        segments: {
          'Y': [900, 2400, 900],
          'X': [1620, 1980, 0],
        },
      );
      final res = await MatchingService(faux).pourDemande(
        demande(souhaitee: h(8, 15)),
        [trajet('X'), trajet('Y')],
      );
      expect(ids(res), ['Y', 'X']);
    });

    test('un trajet dont le routage échoue est ignoré', () async {
      final faux = FauxItineraireTrajet(echouePour: {'BAD'});
      final res = await MatchingService(faux).pourDemande(
        demande(souhaitee: h(8, 10)),
        [trajet('BAD'), trajet('OK')],
      );
      expect(ids(res), ['OK']);
    });

    test('à tout égal, le départ le plus tôt passe devant', () async {
      final res = await MatchingService(FauxItineraireTrajet()).pourDemande(
        demande(souhaitee: h(8, 10)),
        [trajet('TARD', quand: h(8, 2)), trajet('TOT', quand: h(7, 58))],
      );
      // TOT part à 7h58 (ramassage 8h08, écart 2), TARD à 8h02 (ramassage 8h12,
      // écart 2) : même tranche/détour/écart -> départ le plus tôt (TOT).
      expect(ids(res).first, 'TOT');
    });
  });
}
