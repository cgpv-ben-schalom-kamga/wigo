import 'package:firebase_database/firebase_database.dart';

class FirebaseDbService {
  final DatabaseReference _trajets = FirebaseDatabase.instance.ref('trajets');
  final DatabaseReference _demandes = FirebaseDatabase.instance.ref('demandes');


  /// Ajoute un trajet dans la base de données.
  ///
  /// processus: Creer un espace vide dans la table
  ///           Ajoute le nouveau trajet dans cet esapce
  ///           Permet d,eviter des problemes de conflits
  ///           si plus d'une personne creer un trajet en emême temps
  ///
  /// [data] contient les champs du trajet (départ, arrivée, date, places).
  /// Retourne la clé unique générée par Firebase.
  Future<String> ajouterTrajet(Map<String, Object?> data) async {
    final nouveau = _trajets.push();
    await nouveau.set(data);
    return nouveau.key!;
  }

  /// Écoute en continu les trajets publiés par les conducteurs.
  ///
  /// À chaque ajout ou modification, émet tous les trajets sous la forme
  /// `{clé du trajet: champs du trajet}`.
  Stream<Map<String, Map<String, Object?>>> ecouterTrajets() =>
      _ecouter(_trajets);

  /// Écoute en continu les demandes publiées par les passagers.
  ///
  /// Même forme que [ecouterTrajets] : `{clé de la demande: champs}`.
  Stream<Map<String, Map<String, Object?>>> ecouterDemandes() =>
      _ecouter(_demandes);

  /// Transforme chaque instantané d'un nœud en `{clé: champs}`.
  Stream<Map<String, Map<String, Object?>>> _ecouter(DatabaseReference ref) {
    return ref.onValue.map((event) {
      final resultat = <String, Map<String, Object?>>{};
      for (final enfant in event.snapshot.children) {
        final valeur = enfant.value;
        if (enfant.key != null && valeur is Map) {
          resultat[enfant.key!] = Map<String, Object?>.from(valeur);
        }
      }
      return resultat;
    });
  }

  /// Ajoute une demande de passager dans la base de données.
  ///
  /// Même principe que [ajouterTrajet] : push() réserve une clé unique,
  /// ce qui évite les conflits si deux passagers publient en même temps.
  /// Retourne la clé générée par Firebase.
  Future<String> ajouterDemande(Map<String, Object?> data) async {
    final nouvelle = _demandes.push();
    await nouvelle.set(data);
    return nouvelle.key!;
  }

  /// Met à jour les champs d'un trajet existant (ex. après acceptation d'un
  /// passager : places restantes et liste des passagers acceptés).
  Future<void> majTrajet(String id, Map<String, Object?> data) =>
      _trajets.child(id).update(data);

  /// Met à jour le statut d'une demande (ex. « jumelee » une fois acceptée).
  Future<void> majStatutDemande(String id, String statut) =>
      _demandes.child(id).update({'statut': statut});
}
