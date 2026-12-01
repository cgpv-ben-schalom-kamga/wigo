import 'package:flutter/material.dart';

import '../../core/themes/app_theme.dart';
import '../../demande/widgets/carte_passager_screen.dart';
import '../../trajet/widgets/carte_chauffeur_screen.dart';

/// Onglet Carte, avec un sélecteur entre la vue chauffeur et la vue passager.
///
/// Les deux vues restent en mémoire pour garder leur état.
/// Source : https://api.flutter.dev/flutter/widgets/IndexedStack-class.html
class CarteScreen extends StatefulWidget {
  const CarteScreen({super.key});

  @override
  State<CarteScreen> createState() => _CarteScreenState();
}

class _CarteScreenState extends State<CarteScreen> {
  /// Vue affichée : 0 pour le chauffeur, 1 pour le passager.
  int _role = 0;

  @override
  Widget build(BuildContext context) {
    final haut = MediaQuery.of(context).padding.top;
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(14, haut + 8, 14, 0),
            child: _selecteurRole(),
          ),
          Expanded(
            child: IndexedStack(
              index: _role,
              children: const [
                CarteChauffeurView(),
                CartePassagerView(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Sélecteur entre les deux vues.
  Widget _selecteurRole() {
    return Material(
      elevation: 4,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(14),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            _segment('Chauffeur', 0, WigoCouleurs.marine),
            _segment('Passager', 1, WigoCouleurs.vert),
          ],
        ),
      ),
    );
  }

  /// Bouton du sélecteur, coloré en [actif] quand il est choisi.
  Widget _segment(String libelle, int valeur, Color actif) {
    final estActif = _role == valeur;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () => setState(() => _role = valeur),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: estActif ? actif : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          alignment: Alignment.center,
          child: Text(
            libelle,
            style: TextStyle(
              fontSize: 14,
              fontWeight: estActif ? FontWeight.w700 : FontWeight.w600,
              color: estActif ? Colors.white : const Color(0xFF64748B),
            ),
          ),
        ),
      ),
    );
  }
}
