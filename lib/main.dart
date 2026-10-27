import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/repositories/trajet_repository.dart';
import 'data/services/firebase_service.dart';
import 'firebase_options.dart';
import 'routing/router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const WigoApp());
}

/// Racine de l'application : fournit les dépendances et branche le routeur.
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
      ],
      child: MaterialApp.router(
        title: 'Wigo',
        routerConfig: router,
      ),
    );
  }
}