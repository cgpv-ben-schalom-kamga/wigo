import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../domain/models/trajet.dart';
import '../ui/core/widgets/scaffold_avec_nav.dart';
import '../ui/trajet/widgets/accueil_screen.dart';
import '../ui/trajet/widgets/publier_trajet_screen.dart';
import '../ui/trajet/widgets/liste_trajets_screen.dart';
import '../ui/trajet/widgets/correspondances_screen.dart';
import '../ui/trajet/widgets/carte_chauffeur_screen.dart';
import '../ui/demande/widgets/publier_demande_screen.dart';
import '../ui/demande/widgets/carte_passager_screen.dart';

/// Navigateur racine : les écrans poussés avec cette clé couvrent la barre
/// du bas (formulaire plein écran).
final _cleRacine = GlobalKey<NavigatorState>();

/// Routeur de l'application.
///
/// Une barre de navigation à 4 onglets (Accueil, Trajets, Demande, Carte) via
/// StatefulShellRoute : chaque onglet garde son état. Les écrans de détail
/// d'un onglet (passagers compatibles d'un trajet) s'empilent dans l'onglet,
/// la barre reste visible ; le formulaire de publication, lui, est poussé
/// par-dessus la barre.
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
                // Formulaire dans l'onglet Trajets : la barre reste visible.
                GoRoute(
                  path: 'publier',
                  builder: (context, state) => const PublierTrajetScreen(),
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
              routes: [
                GoRoute(
                  path: 'carte',
                  builder: (context, state) => const CartePassagerScreen(),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/carte',
              builder: (context, state) => const CarteChauffeurScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);
