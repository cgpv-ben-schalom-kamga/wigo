import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/demande.dart';
import '../../domain/models/trajet.dart';
import '../../domain/services/plan_nettoyage.dart';
import '../services/firebase_service.dart';

/// Nettoyage des données par l'application.
///
/// Realtime Database n'efface rien tout seul : décision du projet, c'est
/// l'app qui nettoie (au lancement puis toutes les 5 min) ; une tâche
/// serveur planifiée viendra plus tard.
class NettoyageRepository {
  NettoyageRepository({required this._firebaseService});

  final FirebaseDbService _firebaseService;

  /// Intervalle entre deux nettoyages pendant que l'app est ouverte.
  static const intervalle = Duration(minutes: 5);

  Timer? _minuterie;

  /// Lance un nettoyage tout de suite, puis toutes les [intervalle].
  void demarrer() {
    unawaited(nettoyerSansErreur());
    _minuterie?.cancel();
    _minuterie = Timer.periodic(intervalle, (_) => nettoyerSansErreur());
  }

  /// Comme [nettoyer], mais une erreur (réseau, données) est seulement
  /// journalisée : le nettoyage ne doit jamais bloquer l'app.
  Future<void> nettoyerSansErreur() async {
    try {
      final n = await nettoyer();
      if (n > 0) debugPrint('Nettoyage : $n chemin(s) effacé(s) ou archivé(s)');
    } catch (e) {
      debugPrint('Nettoyage : $e');
    }
  }

  /// Efface les demandes expirées et archive les trajets terminés depuis
  /// plus de 15 min (copie dans `journal`, puis suppression du trajet, de sa
  /// position, de ses liens de suivi et de ses demandes). Le tout en une
  /// seule écriture. Retourne le nombre de chemins modifiés.
  Future<int> nettoyer({DateTime? maintenant}) async {
    final now = maintenant ?? DateTime.now();
    final brutsDemandes = await _firebaseService.lireUneFois('demandes');
    final brutsTrajets = await _firebaseService.lireUneFois('trajets');

    // Une donnée mal formée est ignorée (jamais effacée par erreur).
    final demandes = <Demande>[];
    for (final e in brutsDemandes.entries) {
      try {
        demandes.add(Demande.fromMap(e.key, e.value));
      } catch (_) {
        // Donnée mal formée : ignorée.
      }
    }
    final trajets = <Trajet>[];
    final jetons = <String, Iterable<String>>{};
    for (final e in brutsTrajets.entries) {
      try {
        trajets.add(Trajet.fromMap(e.key, e.value));
        final suivis = e.value['suivis'];
        if (suivis is Map) jetons[e.key] = suivis.keys.map((k) => '$k');
      } catch (_) {
        // Donnée mal formée : ignorée.
      }
    }

    final plan = PlanNettoyage.calculer(
      demandes: demandes,
      trajets: trajets,
      maintenant: now,
    );
    if (plan.vide) return 0;

    final chemins = <String, Object?>{};
    for (final id in plan.demandes) {
      chemins['demandes/$id'] = null;
    }
    for (final t in plan.trajets) {
      chemins['journal/${t.id}'] = {
        ...t.toMap(),
        'archiveLe': now.toIso8601String(),
      };
      chemins['trajets/${t.id}'] = null;
      chemins['positions/${t.id}'] = null;
      for (final jeton in jetons[t.id] ?? const <String>[]) {
        chemins['suivis/$jeton'] = null;
      }
      for (final p in t.passagersAcceptes) {
        chemins['demandes/${p.demandeId}'] = null;
      }
    }
    await _firebaseService.majMultiple(chemins);
    return chemins.length;
  }
}
