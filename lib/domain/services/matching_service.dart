import 'dart:math';

import '../models/correspondance.dart';
import '../models/demande.dart';
import '../models/trajet.dart';
import 'calcul_itineraire.dart';

/// Croise les trajets des chauffeurs avec les demandes des passagers.
///
/// Les durées de conduite viennent de [CalculItineraire] : Mapbox dans
/// l'app, durées factices dans les tests.
class MatchingService {
  MatchingService(
    this._itineraire, {
    this.parametres = const ParametresMatching(),
  });

  final CalculItineraire _itineraire;
  final ParametresMatching parametres;

  /// Demandes compatibles avec [trajet], de la meilleure à la moins bonne.
  ///
  /// Filtre d'abord sans réseau, mesure ensuite chaque demande (écart et
  /// détour), garde celles sous les seuils du cahier, puis trie. Une demande
  /// dont l'itinéraire échoue est ignorée. [maintenant] sert aux tests.
  Future<List<Correspondance>> pourTrajet(
    Trajet trajet,
    List<Demande> demandes, {
    DateTime? maintenant,
  }) async {
    final now = maintenant ?? DateTime.now();
    final candidates = demandes
        .where((d) => _eligible(trajet, d, now))
        .toList();
    if (candidates.isEmpty) return const [];

    // Le trajet direct est le même pour toutes les demandes : un seul appel.
    final directSec = _somme(
      await _itineraire.dureesSegments([trajet.depart, trajet.arrivee]),
    );

    final mesures = await Future.wait(
      candidates.map((d) => _mesurer(trajet, d, directSec)),
    );
    final retenues = <Correspondance>[
      for (final c in mesures)
        if (c != null &&
            c.ecartMin <= parametres.ecartMaxMin &&
            c.detourMin <= parametres.detourMaxMin)
          c,
    ];
    retenues.sort(_comparer);
    return retenues;
  }

  /// Filtre sans appel réseau : demande active, non expirée, assez de
  /// places, heure souhaitée pas trop avant le départ du chauffeur.
  bool _eligible(Trajet t, Demande d, DateTime now) {
    final plusTot = t.dateHeure.subtract(
      Duration(minutes: parametres.ecartMaxMin),
    );
    return d.statut == StatutDemande.active &&
        d.expireLe.isAfter(now) &&
        d.nbPersonnes <= t.placesDisponibles &&
        !d.heureSouhaitee.isBefore(plusTot);
  }

  /// Mesure l'écart et le détour d'une demande ; null si l'itinéraire échoue.
  Future<Correspondance?> _mesurer(Trajet t, Demande d, int directSec) async {
    final List<int> segments;
    try {
      segments = await _itineraire.dureesSegments([
        t.depart,
        d.depart,
        d.arrivee,
        t.arrivee,
      ]);
    } catch (_) {
      return null;
    }
    if (segments.length != 3) return null;

    final ramassage = t.dateHeure.add(Duration(seconds: segments[0]));
    final depose = ramassage.add(Duration(seconds: segments[1]));

    // Un détour négatif (cas rare de routage) compte pour zéro.
    final detourMin = max(0, ((_somme(segments) - directSec) / 60).round());

    final reference = d.typeHeure == TypeHeure.depart ? ramassage : depose;
    final ecartMin = (reference.difference(d.heureSouhaitee).inSeconds.abs() /
            60)
        .round();

    return Correspondance(
      demande: d,
      ecartMin: ecartMin,
      detourMin: detourMin,
      ramassageEstime: ramassage,
      deposeEstimee: depose,
    );
  }

  /// Ordre de tri du cahier : tranche d'écart, plus petit détour, écart
  /// exact, puis publication la plus ancienne.
  static int _comparer(Correspondance a, Correspondance b) {
    final tranche = a.trancheEcart.compareTo(b.trancheEcart);
    if (tranche != 0) return tranche;
    final detour = a.detourMin.compareTo(b.detourMin);
    if (detour != 0) return detour;
    final ecart = a.ecartMin.compareTo(b.ecartMin);
    if (ecart != 0) return ecart;
    return a.demande.creeLe.compareTo(b.demande.creeLe);
  }

  /// Trajets compatibles avec [demande], du meilleur au moins bon.
  /// Même logique que [pourTrajet], vue du côté passager.
  Future<List<CorrespondanceTrajet>> pourDemande(
    Demande demande,
    List<Trajet> trajets, {
    DateTime? maintenant,
  }) async {
    final candidats = trajets
        .where((t) => _trajetEligible(t, demande))
        .toList();
    if (candidats.isEmpty) return const [];

    final mesures = await Future.wait(
      candidats.map((t) => _mesurerTrajet(t, demande)),
    );
    final retenues = <CorrespondanceTrajet>[
      for (final c in mesures)
        if (c != null &&
            c.ecartMin <= parametres.ecartMaxMin &&
            c.detourMin <= parametres.detourMaxMin)
          c,
    ];
    retenues.sort(_comparerTrajet);
    return retenues;
  }

  /// Filtre sans appel réseau : assez de places, heure souhaitée pas trop
  /// avant le départ du chauffeur.
  bool _trajetEligible(Trajet t, Demande d) {
    final plusTot = t.dateHeure.subtract(
      Duration(minutes: parametres.ecartMaxMin),
    );
    return t.placesDisponibles >= d.nbPersonnes &&
        !d.heureSouhaitee.isBefore(plusTot);
  }

  /// Mesure l'écart et le détour d'un trajet ; null si l'itinéraire échoue.
  Future<CorrespondanceTrajet?> _mesurerTrajet(Trajet t, Demande d) async {
    final List<int> direct;
    final List<int> segments;
    try {
      direct = await _itineraire.dureesSegments([t.depart, t.arrivee]);
      segments = await _itineraire.dureesSegments([
        t.depart,
        d.depart,
        d.arrivee,
        t.arrivee,
      ]);
    } catch (_) {
      return null;
    }
    if (segments.length != 3) return null;

    final ramassage = t.dateHeure.add(Duration(seconds: segments[0]));
    final depose = ramassage.add(Duration(seconds: segments[1]));
    final detourMin = max(0, ((_somme(segments) - _somme(direct)) / 60).round());
    final reference = d.typeHeure == TypeHeure.depart ? ramassage : depose;
    final ecartMin =
        (reference.difference(d.heureSouhaitee).inSeconds.abs() / 60).round();

    return CorrespondanceTrajet(
      trajet: t,
      ecartMin: ecartMin,
      detourMin: detourMin,
      ramassageEstime: ramassage,
      deposeEstimee: depose,
    );
  }

  /// Même ordre que [_comparer] ; départage final sur l'heure de départ.
  static int _comparerTrajet(CorrespondanceTrajet a, CorrespondanceTrajet b) {
    final tranche = a.trancheEcart.compareTo(b.trancheEcart);
    if (tranche != 0) return tranche;
    final detour = a.detourMin.compareTo(b.detourMin);
    if (detour != 0) return detour;
    final ecart = a.ecartMin.compareTo(b.ecartMin);
    if (ecart != 0) return ecart;
    return a.trajet.dateHeure.compareTo(b.trajet.dateHeure);
  }

  /// Somme d'une liste de durées.
  static int _somme(List<int> valeurs) =>
      valeurs.fold(0, (somme, v) => somme + v);
}
