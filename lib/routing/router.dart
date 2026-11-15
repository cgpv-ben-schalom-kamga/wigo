import 'package:go_router/go_router.dart';

import '../ui/trajet/widgets/accueil_screen.dart';
import '../ui/trajet/widgets/publier_trajet_screen.dart';
import '../ui/trajet/widgets/liste_trajets_screen.dart';
import '../ui/trajet/widgets/correspondances_screen.dart';
import '../ui/trajet/widgets/carte_test_screen.dart';
import '../domain/models/trajet.dart';

import '../ui/demande/widgets/publier_demande_screen.dart';

/// Routeur de l'application : associe chaque chemin à un écran.
final router = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const AccueilScreen(),
    ),
    GoRoute(
      path: '/publier',
      builder: (context, state) => const PublierTrajetScreen(),
    ),
    GoRoute(
      path: '/trajets',
      builder: (context, state) => const ListeTrajetsScreen(),
    ),

    GoRoute(
      path: '/demande',
      builder: (context, state) => const PublierDemandeScreen(),
    ),

    GoRoute(
      path: '/carte-test',
      builder: (context, state) => const CarteTestScreen(),
    ),

    // Le trajet est passé en `extra` depuis la liste (pas de lecture par id).
    GoRoute(
      path: '/correspondances',
      builder: (context, state) =>
          CorrespondancesScreen(trajet: state.extra! as Trajet),
    ),
  ],
);