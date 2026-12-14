import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../services/live_services.dart';
import '../firebase_options.dart';

class AppBackend {
  static const local = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
  static late FirebaseApp app;
  static bool _ready = false;
  static FirebaseAuth get auth => FirebaseAuth.instanceFor(app: app);
  static FirebaseFirestore get firestore =>
      FirebaseFirestore.instanceFor(app: app);
  static FirebaseStorage get storage => FirebaseStorage.instanceFor(
    app: app,
    bucket: local ? 'gs://demo-focusnflow.appspot.com' : null,
  );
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
      await storage.useStorageEmulator('10.0.2.2', 9199);
      try {
        await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(false);
        await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
          false,
        );
        await FirebaseMessaging.instance.setAutoInitEnabled(false);
      } catch (_) {}
    } else {
      app = Firebase.apps.any((item) => item.name == '[DEFAULT]')
          ? Firebase.app()
          : await Firebase.initializeApp(
              options: DefaultFirebaseOptions.currentPlatform,
            );
    }
    try {
      storage.setMaxUploadRetryTime(const Duration(seconds: 15));
    } catch (_) {}
    if (!local) {
      try {
        await LiveServices.initialize();
      } catch (_) {
        /* Core features remain available if monitoring setup fails. */
      }
    }
    _ready = true;
  }
}
