import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/demande.dart';
import '../../domain/models/trajet.dart';
import '../../domain/services/plan_nettoyage.dart';
import '../services/firebase_service.dart';

/// Nettoyage périodique des données expirées.
///
/// TODO: remplacer par une tâche planifiée côté serveur.
class NettoyageRepository {
  NettoyageRepository({required this._firebaseService});

  final FirebaseDbService _firebaseService;

  /// Intervalle entre deux nettoyages pendant que l'app est ouverte.
  ///
  /// Décision du prototype : 1 min, pour qu'un trajet terminé disparaisse
  /// vite.
  static const intervalle = Duration(minutes: 1);

  /// Minuterie active, ou null avant [demarrer].
  Timer? _minuterie;

  /// Lance un nettoyage tout de suite, puis toutes les [intervalle].
  void demarrer() {
    unawaited(nettoyerSansErreur());
    _minuterie?.cancel();
    _minuterie = Timer.periodic(intervalle, (_) => nettoyerSansErreur());
  }

  /// Lance [nettoyer] et journalise une erreur au lieu de la propager.
  Future<void> nettoyerSansErreur() async {
    try {
      final n = await nettoyer();
      if (n > 0) debugPrint('Nettoyage : $n chemin(s) effacé(s) ou archivé(s)');
    } catch (e) {
      debugPrint('Nettoyage : $e');
    }
  }

  /// Applique le [PlanNettoyage] du moment et retourne le nombre d'éléments
  /// traités.
  Future<int> nettoyer({DateTime? maintenant}) async {
    final now = maintenant ?? DateTime.now();
    final brutsDemandes = await _firebaseService.lireUneFois('demandes');
    final brutsTrajets = await _firebaseService.lireUneFois('trajets');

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
