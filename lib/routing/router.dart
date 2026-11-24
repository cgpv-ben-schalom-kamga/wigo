import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../domain/models/trajet.dart';
import '../ui/core/widgets/scaffold_avec_nav.dart';
import '../ui/trajet/widgets/accueil_screen.dart';
import '../ui/trajet/widgets/publier_trajet_screen.dart';
import '../ui/trajet/widgets/liste_trajets_screen.dart';
import '../ui/trajet/widgets/correspondances_screen.dart';
import '../ui/carte/widgets/carte_screen.dart';
import '../ui/demande/widgets/publier_demande_screen.dart';

/// Navigateur racine de l'application.
final _cleRacine = GlobalKey<NavigatorState>();

/// Routeur de l'application : 4 onglets (Accueil, Trajets, Demande, Carte)
/// qui gardent chacun leur état
/// Source : https://pub.dev/documentation/go_router/latest/go_router/StatefulShellRoute-class.html
final router = GoRouter(
  navigatorKey: _cleRacine,
  initialLocation: '/accueil',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          ScaffoldAvecNav(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/accueil',
              builder: (context, state) => const AccueilScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/trajets',
              builder: (context, state) => const ListeTrajetsScreen(),
              routes: [
                GoRoute(
                  path: 'correspondances',
                  builder: (context, state) =>
                      CorrespondancesScreen(trajet: state.extra! as Trajet),
                ),
                // Formulaire de publication, dans l'onglet Trajets.
                GoRoute(
                  path: 'publier',
                  // extra : le trajet à modifier (absent pour en publier un).
                  builder: (context, state) =>
                      PublierTrajetScreen(trajet: state.extra as Trajet?),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/demande',
              builder: (context, state) => const PublierDemandeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            // Onglet Carte : sélecteur Chauffeur / Passager en haut.
            GoRoute(
              path: '/carte',
              builder: (context, state) => const CarteScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);
