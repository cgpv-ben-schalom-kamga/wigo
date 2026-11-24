import '../models/demande.dart';
import '../models/trajet.dart';

/// classe definissant ce que le nettoyage doit effacer à un instant donné.
///
/// Regles: une demande expire à son heure souhaitée + 5 min puis elle est effacée ;
/// un trajet terminé reste lisible 15 min (lien de suivi) puis est marqué dans le journal.
class PlanNettoyage {
  const PlanNettoyage({required this.demandes, required this.trajets});

  /// Délai après la fin d'un trajet avant son archivage
  static const delaiApresFin = Duration(minutes: 15);

  /// liste des ids des demandes expirées à supprimer.
  final List<String> demandes;

  /// Trajets terminés à archiver dans le journal puis à supprimer.
  final List<Trajet> trajets;

  /// Vrai s'il n'y a rien à effacer.
  bool get vide => demandes.isEmpty && trajets.isEmpty;

  /// Definition du plan de nettoyage des données
  /// en fonction des données lues et des heures
  factory PlanNettoyage.calculer({
    required List<Demande> demandes,
    required List<Trajet> trajets,
    required DateTime maintenant,
  }) {
    // Demandes encore liées à un trajet existant : effacées avec ce trajet.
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
