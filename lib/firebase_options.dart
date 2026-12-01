// Configuration Firebase du projet, générée par `flutterfire configure`.
// ignore_for_file: type=lint

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;


class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web - '
        'you can reconfigure this by running the FlutterFire CLI again.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBy04ZPEjpLmgcCAW0QzySftc9o-AKX-Mo',
    appId: '1:204908943914:android:f5ba71e10a136b9e384153',
    messagingSenderId: '204908943914',
    projectId: 'wigo-covoiturage',
    databaseURL: 'https://wigo-covoiturage-default-rtdb.firebaseio.com',
    storageBucket: 'wigo-covoiturage.firebasestorage.app',
  );
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCoQgpnYxvAo2fsCp8KsLiBSpMH09ULlsE',
    appId: '1:204908943914:ios:0837e07f49c4d408384153',
    messagingSenderId: '204908943914',
    projectId: 'wigo-covoiturage',
    databaseURL: 'https://wigo-covoiturage-default-rtdb.firebaseio.com',
    storageBucket: 'wigo-covoiturage.firebasestorage.app',
    iosBundleId: 'com.wigo.wigo',
  );
}
