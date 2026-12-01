import 'package:firebase_database/firebase_database.dart';

/// Accès à Firebase Realtime Database.
///
/// Lit et écrit les trajets, les demandes, les positions des chauffeurs et
/// les liens de suivi.
/// Source : https://firebase.google.com/docs/database/flutter/read-and-write
class FirebaseDbService {
  final DatabaseReference _trajets = FirebaseDatabase.instance.ref('trajets');
  final DatabaseReference _demandes = FirebaseDatabase.instance.ref('demandes');

  /// Positions en direct des chauffeurs, par id de trajet.
  ///
  /// Séparées des trajets pour que la page de suivi publique ne lise jamais
  /// les adresses.
  final DatabaseReference _positions = FirebaseDatabase.instance.ref('positions');

  /// Liens de suivi partagés par les passagers, par jeton.
  final DatabaseReference _suivis = FirebaseDatabase.instance.ref('suivis');


  /// Ajoute un trajet et retourne la clé créée par Firebase.
  ///
  /// `push()` réserve une clé unique : deux chauffeurs qui publient en même
  /// temps ne s'écrasent pas.
  Future<String> ajouterTrajet(Map<String, Object?> data) async {
    final nouveau = _trajets.push();
    await nouveau.set(data);
    return nouveau.key!;
  }

  /// Trajets publiés, mis à jour en temps réel, sous la forme `{clé: champs}`.
  Stream<Map<String, Map<String, Object?>>> ecouterTrajets() =>
      _ecouter(_trajets);

  /// Demandes publiées, mises à jour en temps réel, sous la forme
  /// `{clé: champs}`.
  Stream<Map<String, Map<String, Object?>>> ecouterDemandes() =>
      _ecouter(_demandes);

  /// Contenu de [ref] à chaque changement, sous la forme `{clé: champs}`.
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

  /// Ajoute une demande et retourne la clé créée par Firebase.
  ///
  /// Même principe que [ajouterTrajet].
  Future<String> ajouterDemande(Map<String, Object?> data) async {
    final nouvelle = _demandes.push();
    await nouvelle.set(data);
    return nouvelle.key!;
  }

  /// Met à jour les champs [data] du trajet [id].
  Future<void> majTrajet(String id, Map<String, Object?> data) =>
      _trajets.child(id).update(data);

  /// Remplace le statut de la demande [id].
  Future<void> majStatutDemande(String id, String statut) =>
      _demandes.child(id).update({'statut': statut});

  /// Met à jour la position publique d'un trajet : position, statut, heures
  /// de début et de fin.
  Future<void> majPosition(String trajetId, Map<String, Object?> data) =>
      _positions.child(trajetId).update(data);

  /// Position publique d'un trajet en temps réel, ou null s'il n'y en a pas.
  Stream<Map<String, Object?>?> ecouterPosition(String trajetId) =>
      _positions.child(trajetId).onValue.map((event) {
        final v = event.snapshot.value;
        return v is Map ? Map<String, Object?>.from(v) : null;
      });


  /// Contenu actuel du nœud [noeud], lu une seule fois.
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

  /// Écrit plusieurs chemins en une seule opération.
  ///
  /// Tout réussit ou rien n'est écrit ; une valeur `null` supprime le chemin.
  /// Source : https://firebase.google.com/docs/database/flutter/read-and-write#updating_or_deleting_data
  Future<void> majMultiple(Map<String, Object?> chemins) =>
      FirebaseDatabase.instance.ref().update(chemins);

  /// Ajoute un lien de suivi et retourne son jeton (la clé Firebase).
  Future<String> creerSuivi(Map<String, Object?> data) async {
    final nouveau = _suivis.push();
    await nouveau.set(data);
    return nouveau.key!;
  }
}
