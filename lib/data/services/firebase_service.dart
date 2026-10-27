import 'package:firebase_database/firebase_database.dart';

class FirebaseDbService {
  final DatabaseReference _trajets = FirebaseDatabase.instance.ref('trajets');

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
  Stream<Map<String, Map<String, Object?>>> ecouterTrajets() {
    return _trajets.onValue.map((event) {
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
}