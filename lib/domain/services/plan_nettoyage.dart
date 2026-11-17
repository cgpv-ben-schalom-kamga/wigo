import '../models/demande.dart';
import '../models/trajet.dart';

/// Ce que le nettoyage doit effacer à un instant donné.
///
/// Cahier : une demande expire à son heure souhaitée + 5 min puis est
/// effacée ; un trajet terminé reste lisible 15 min (lien de suivi) puis
/// passe au journal.
class PlanNettoyage {
  const PlanNettoyage({required this.demandes, required this.trajets});

  /// Délai après la fin d'un trajet avant son archivage (cahier :
  /// `partage.expirationApresFinMin` = 15).
  static const delaiApresFin = Duration(minutes: 15);

  /// Ids des demandes expirées à supprimer.
  final List<String> demandes;

  /// Trajets terminés à archiver dans le journal puis à supprimer.
  final List<Trajet> trajets;

  /// Vrai s'il n'y a rien à effacer.
  bool get vide => demandes.isEmpty && trajets.isEmpty;

  /// Calcule le plan à partir des données lues et de l'heure [maintenant].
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
