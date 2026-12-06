import '../models/trajet.dart';
import 'calcul_itineraire.dart';

/// Ordre des arrêts d'un trajet qui donne la durée totale la plus courte.
///
/// C'est un problème de ramassage et livraison : chaque passager doit être
/// ramassé avant d'être déposé. Mapbox donne la durée entre chaque paire de
/// points, puis tous les ordres permis sont comparés.
/// Source : https://developers.google.com/optimization/routing/pickup_delivery
class OrdreArrets {
  OrdreArrets(this._itineraire);

  final CalculItineraire _itineraire;

  /// Nombre de passagers jusqu'auquel tous les ordres sont comparés.
  ///
  /// Au-delà, le calcul devient trop long : on choisit à chaque étape
  /// l'arrêt permis le plus proche.
  static const maxPassagersExact = 5;

  /// Durée utilisée quand Mapbox ne trouve aucune route entre deux points.
  static const _sansRoute = 1 << 30;

  /// Clés des arrêts de [t] dans le meilleur ordre.
  ///
  /// En cas d'erreur réseau, garde l'ordre actuel de [Trajet.arrets].
  Future<List<String>> calculer(Trajet t) async {
    final actuel = t.arrets;
    if (t.passagersAcceptes.length < 2) return [for (final a in actuel) a.cle];
    final passagers = t.passagersAcceptes;
    // Indices de la matrice : 0 = départ, 1 + 2p = ramassage du passager p,
    // 2 + 2p = sa dépose, et le dernier = arrivée.
    final points = [
      t.depart,
      for (final p in passagers) ...[p.depart, p.arrivee],
      t.arrivee,
    ];
    try {
      final durees = await _itineraire.matriceDurees(points);
      final indexDe = {
        for (var p = 0; p < passagers.length; p++) ...{
          Trajet.cleRamassage(passagers[p].demandeId): 2 * p,
          Trajet.cleDepose(passagers[p].demandeId): 2 * p + 1,
        },
      };
      final ordre = meilleurOrdre(
        etats: [for (final p in passagers) p.etat],
        ordreActuel: [for (final a in actuel) indexDe[a.cle]!],
        duree: (de, vers) => durees[de][vers] ?? _sansRoute,
      );
      return [
        for (final s in ordre)
          s.isEven
              ? Trajet.cleRamassage(passagers[s ~/ 2].demandeId)
              : Trajet.cleDepose(passagers[s ~/ 2].demandeId),
      ];
    } catch (_) {
      return [for (final a in actuel) a.cle];
    }
  }

  /// Meilleur ordre des arrêts, en indices d'arrêt.
  ///
  /// L'arrêt `2p` est le ramassage du passager p et `2p + 1` sa dépose.
  /// [duree] prend des indices de matrice : 0 pour le départ, `s + 1` pour
  /// l'arrêt s et `2 × passagers + 1` pour l'arrivée. Les arrêts déjà faits
  /// selon [etats] gardent leur place de [ordreActuel], au début.
  static List<int> meilleurOrdre({
    required List<EtatPassager> etats,
    required List<int> ordreActuel,
    required int Function(int de, int vers) duree,
  }) {
    final n = etats.length;
    final arrivee = 2 * n + 1;
    bool fait(int s) => s.isEven
        ? etats[s ~/ 2] != EtatPassager.enAttente
        : etats[s ~/ 2] == EtatPassager.depose;

    final prefixe = [for (final s in ordreActuel) if (fait(s)) s];
    final restants = [for (var s = 0; s < 2 * n; s++) if (!fait(s)) s];
    final visites = {...prefixe};
    final debut = prefixe.isEmpty ? 0 : prefixe.last + 1;
    // Une dépose n'est permise qu'une fois le ramassage fait.
    bool permis(int s) => s.isEven || visites.contains(s - 1);

    if (n > maxPassagersExact) {
      // Glouton : l'arrêt permis le plus proche, jusqu'au dernier.
      final ordre = [...prefixe];
      var ici = debut;
      final aFaire = {...restants};
      while (aFaire.isNotEmpty) {
        final prochain = aFaire.where(permis).reduce(
          (a, b) => duree(ici, a + 1) <= duree(ici, b + 1) ? a : b,
        );
        ordre.add(prochain);
        visites.add(prochain);
        aFaire.remove(prochain);
        ici = prochain + 1;
      }
      return ordre;
    }

    // Recherche complète avec élagage : une branche plus longue que le
    // meilleur ordre trouvé est abandonnée.
    var meilleur = <int>[...prefixe, ...restants];
    var meilleureDuree = -1;
    final chemin = <int>[];
    void explorer(int ici, int total) {
      if (meilleureDuree >= 0 && total >= meilleureDuree) return;
      if (chemin.length == restants.length) {
        final fin = total + duree(ici, arrivee);
        if (meilleureDuree < 0 || fin < meilleureDuree) {
          meilleureDuree = fin;
          meilleur = [...prefixe, ...chemin];
        }
        return;
      }
      for (final s in restants) {
        if (visites.contains(s) || !permis(s)) continue;
        visites.add(s);
        chemin.add(s);
        explorer(s + 1, total + duree(ici, s + 1));
        chemin.removeLast();
        visites.remove(s);
      }
    }

    explorer(debut, 0);
    return meilleur;
  }
}
