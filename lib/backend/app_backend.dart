import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';

class AppBackend {
  static const local = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
  static late FirebaseApp app;
  static bool _ready = false;
  static FirebaseAuth get auth => FirebaseAuth.instanceFor(app: app);
  static FirebaseFirestore get firestore =>
      FirebaseFirestore.instanceFor(app: app);
  static FirebaseFunctions get functions =>
      FirebaseFunctions.instanceFor(app: app, region: 'us-east1');

  static Future<void> initialize() async {
    if (_ready) {
      return;
    }
    if (local) {
      app = Firebase.apps.any((item) => item.name == 'focusnflow-local')
          ? Firebase.app('focusnflow-local')
          : await Firebase.initializeApp(
              name: 'focusnflow-local',
              options: FirebaseOptions(
                apiKey: DefaultFirebaseOptions.currentPlatform.apiKey,
                appId: '1:1234567890:android:1234567890abcdef',
                messagingSenderId: '1234567890',
                projectId: 'demo-focusnflow',
              ),
            );
      await auth.useAuthEmulator('10.0.2.2', 9099);
      firestore.useFirestoreEmulator('10.0.2.2', 8080);
      functions.useFunctionsEmulator('10.0.2.2', 5001);
    } else {
      app = Firebase.apps.any((item) => item.name == '[DEFAULT]')
          ? Firebase.app()
          : await Firebase.initializeApp(
              options: DefaultFirebaseOptions.currentPlatform,
            );
    }
    _ready = true;
  }
}
