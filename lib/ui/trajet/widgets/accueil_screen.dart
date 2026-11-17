import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/themes/app_theme.dart';

/// Onglet Accueil (maquette) : en-tête, les deux actions principales, un
/// rappel du ramassage et un carrousel d'annonces en bas.
class AccueilScreen extends StatelessWidget {
  const AccueilScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: Column(
        children: [
          _entete(context),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
              children: [
                const Text(
                  'Où allez-vous\naujourd\'hui ?',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 16),
                _carteAction(
                  context,
                  icone: Icons.directions_car_outlined,
                  fond: const Color(0xFFE6F0FB),
                  couleur: WigoCouleurs.bleu,
                  titre: 'Je conduis',
                  sousTitre:
                      'Publie un trajet et vois les passagers compatibles',
                  onTap: () => context.push('/trajets/publier'),
                ),
                const SizedBox(height: 14),
                _carteAction(
                  context,
                  icone: Icons.search,
                  fond: const Color(0xFFE4F6EB),
                  couleur: WigoCouleurs.vert,
                  titre: 'Je cherche un trajet',
                  sousTitre: 'Publie une demande, vois les trajets compatibles',
                  onTap: () => context.go('/demande'),
                ),
                const SizedBox(height: 16),
                _bandeauRamassage(),
              ],
            ),
          ),
          _carrouselAnnonces(),
        ],
      ),
    );
  }

  /// En-tête marine avec le logo et le nom de l'app.
  Widget _entete(BuildContext context) {
    final haut = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(22, haut + 14, 22, 22),
      decoration: const BoxDecoration(
        color: WigoCouleurs.marine,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: WigoCouleurs.bleu,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.route, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 11),
              const Text(
                'Wigo',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Covoiturage avec ramassage · Victoriaville',
            style: TextStyle(
              color: Color(0xFFAFCBE8),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  /// Carte cliquable d'une action principale (Je conduis / Je cherche).
  Widget _carteAction(
    BuildContext context, {
    required IconData icone,
    required Color fond,
    required Color couleur,
    required String titre,
    required String sousTitre,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      elevation: 2,
      shadowColor: Colors.black12,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: fond,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icone, color: couleur, size: 26),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titre,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      sousTitre,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFF9AA6B6)),
            ],
          ),
        ),
      ),
    );
  }

  /// Bandeau orange qui rappelle le principe du ramassage.
  Widget _bandeauRamassage() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: WigoCouleurs.orange,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.place_outlined, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Le ramassage en cours de route : plus de trajets possibles '
              'qu\'un covoiturage classique.',
              style: TextStyle(
                fontSize: 12.5,
                color: Color(0xFF8A5212),
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Zone publicitaire : carrousel horizontal d'annonces (vides pour
  /// l'instant).
  Widget _carrouselAnnonces() {
    const annonces = [
      (titre: 'Espace publicitaire', fond: Color(0xFFE6F0FB), icone: Color(0xFF89AAD0)),
      (titre: 'Commerces locaux', fond: Color(0xFFE4F6EB), icone: Color(0xFF6CC28C)),
      (titre: 'Partenaires', fond: Color(0xFFFFF4E8), icone: Color(0xFFF2A65A)),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(22, 0, 22, 8),
            child: Text(
              'ANNONCES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF94A3B8),
                letterSpacing: .5,
              ),
            ),
          ),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              itemCount: annonces.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) => _annonce(annonces[i]),
            ),
          ),
        ],
      ),
    );
  }

  /// Une carte d'annonce du carrousel.
  Widget _annonce(({String titre, Color fond, Color icone}) a) {
    return Container(
      width: 232,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Row(
            children: [
              Container(
                width: 76,
                color: a.fond,
                child: Icon(Icons.image_outlined, color: a.icone, size: 26),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.titre,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Votre annonce ici',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF8A97A8),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF1F6),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'Pub',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF8A97A8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
