import 'package:firebase_database/firebase_database.dart';

/// Accès à Firebase Realtime Database : trajets, demandes, positions des
/// chauffeurs et liens de suivi.
/// Source : https://firebase.google.com/docs/database/flutter/read-and-write
class FirebaseDbService {
  final DatabaseReference _trajets = FirebaseDatabase.instance.ref('trajets');
  final DatabaseReference _demandes = FirebaseDatabase.instance.ref('demandes');

  /// Position en direct des chauffeurs, par id de trajet. Nœud à part pour
  /// que la page de suivi publique ne lise jamais les adresses.
  final DatabaseReference _positions = FirebaseDatabase.instance.ref('positions');

  /// Liens de suivi partageables, par jeton (clé générée par push()).
  final DatabaseReference _suivis = FirebaseDatabase.instance.ref('suivis');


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

  /// Met à jour les champs donnés d'un trajet existant.
  Future<void> majTrajet(String id, Map<String, Object?> data) =>
      _trajets.child(id).update(data);

  /// Change le statut d'une demande (ex. « jumelee » une fois acceptée).
  Future<void> majStatutDemande(String id, String statut) =>
      _demandes.child(id).update({'statut': statut});

  /// Écrit ou met à jour la position publique d'un trajet (position,
  /// statut, heures de début et de fin).
  Future<void> majPosition(String trajetId, Map<String, Object?> data) =>
      _positions.child(trajetId).update(data);

  /// Écoute la position publique d'un trajet (null tant qu'il n'y en a pas).
  Stream<Map<String, Object?>?> ecouterPosition(String trajetId) =>
      _positions.child(trajetId).onValue.map((event) {
        final v = event.snapshot.value;
        return v is Map ? Map<String, Object?>.from(v) : null;
      });

  /// Lit une seule fois tout un nœud (ex. `demandes`) sous la forme
  /// `{clé: champs}`.
  Future<Map<String, Map<String, Object?>>> lireUneFois(String noeud) async {
    final instantane = await FirebaseDatabase.instance.ref(noeud).get();
    final resultat = <String, Map<String, Object?>>{};
    for (final enfant in instantane.children) {
      final valeur = enfant.value;
      if (enfant.key != null && valeur is Map) {
        resultat[enfant.key!] = Map<String, Object?>.from(valeur);
      }
    }
    return resultat;
  }

  /// Écrit plusieurs chemins en une seule opération (tout ou rien) ; une
  /// valeur `null` supprime le chemin.
  /// Source : https://firebase.google.com/docs/database/flutter/read-and-write#updating_or_deleting_data
  Future<void> majMultiple(Map<String, Object?> chemins) =>
      FirebaseDatabase.instance.ref().update(chemins);

  /// Crée un lien de suivi et retourne son jeton (la clé Firebase).
  Future<String> creerSuivi(Map<String, Object?> data) async {
    final nouveau = _suivis.push();
    await nouveau.set(data);
    return nouveau.key!;
  }
}
