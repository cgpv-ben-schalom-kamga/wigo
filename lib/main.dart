import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/repositories/trajet_repository.dart';
import 'data/services/firebase_service.dart';
import 'firebase_options.dart';
import 'routing/router.dart';

import 'ui/core/themes/app_theme.dart';

import 'data/repositories/lieu_repository.dart';
import 'data/services/places_service.dart';

import 'data/repositories/demande_repository.dart';
import 'data/repositories/nettoyage_repository.dart';
import 'data/repositories/suivi_repository.dart';

import 'data/services/geocodage_service.dart';
import 'data/services/identite_service.dart';
import 'data/services/navigation_service.dart';
import 'data/services/localisation_service.dart';
import 'data/services/itineraire_service.dart';
import 'domain/services/calcul_itineraire.dart';
import 'domain/services/matching_service.dart';

/// Point d'entrée de l'application
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialisation de Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Nettoyage des données expirées : au lancement puis toutes les 5 min.
  NettoyageRepository(firebaseService: FirebaseDbService()).demarrer();
  runApp(const WigoApp());
}

/// Racine de l'application
/// Fournit les dépendances et branche le routeur.
class WigoApp extends StatelessWidget {
  const WigoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider(create: (_) => FirebaseDbService()),
        Provider(
          create: (context) =>
              TrajetRepository(firebaseService: context.read()),
        ),
        Provider(create: (_) => PlacesService()),
        Provider(create: (_) => LocalisationService()),
        Provider(create: (_) => IdentiteService()),
        Provider(create: (_) => NavigationService()),
        Provider(create: (_) => GeocodageService()),
        // Exposé sous son interface : le matching ne connaît pas Mapbox.
        Provider<CalculItineraire>(create: (_) => ItineraireService()),
        Provider(
          create: (context) =>
              MatchingService(context.read<CalculItineraire>()),
        ),
        Provider(
          create: (context) => LieuRepository(
            placesService: context.read(),
            localisationService: context.read(),
            geocodageService: context.read(),
          ),
        ),
        Provider(
          create: (context) => DemandeRepository(firebaseService: context.read()),
        ),
        Provider(
          create: (context) => SuiviRepository(firebaseService: context.read()),
        ),
      ],
      child: MaterialApp.router(
        title: 'Wigo',
        theme: appTheme,
        routerConfig: router,
      ),
    );
  }
}