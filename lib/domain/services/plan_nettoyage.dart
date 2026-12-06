import '../models/demande.dart';
import '../models/trajet.dart';

/// Données à effacer ou archiver lors d'un nettoyage.
///
/// Cahier d'analyse : une demande est effacée après son heure + 5 min ; un
/// trajet terminé reste lisible un court délai (lien de suivi), puis passe au
/// journal.
class PlanNettoyage {
  const PlanNettoyage({required this.demandes, required this.trajets});

  /// Délai entre la fin d'un trajet et son archivage.
  ///
  /// Décision du prototype : 1 min au lieu des 15 min du cahier, pour que la
  /// démonstration reparte d'une base propre.
  static const delaiApresFin = Duration(minutes: 1);

  /// Identifiants des demandes expirées à supprimer.
  final List<String> demandes;

  /// Trajets terminés à archiver dans le journal puis à supprimer.
  final List<Trajet> trajets;

  /// Indique s'il n'y a rien à effacer.
  bool get vide => demandes.isEmpty && trajets.isEmpty;

  /// Calcule le plan à partir des données lues et de l'heure [maintenant].
  factory PlanNettoyage.calculer({
    required List<Demande> demandes,
    required List<Trajet> trajets,
    required DateTime maintenant,
  }) {
    // Une demande liée à un trajet existant est effacée avec ce trajet.
    final liees = {
      for (final t in trajets)
        for (final p in t.passagersAcceptes) p.demandeId,
    };
    final demandesExpirees = [
      for (final d in demandes)
        if (d.expireLe.isBefore(maintenant) && !liees.contains(d.id)) d.id,
    ];
    final trajetsFinis = [
      for (final t in trajets)
        if (t.termine &&
            t.finLe != null &&
            t.finLe!.add(delaiApresFin).isBefore(maintenant))
          t,
    ];
    return PlanNettoyage(demandes: demandesExpirees, trajets: trajetsFinis);
  }
}
