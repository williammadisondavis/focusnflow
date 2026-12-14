import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

import '../backend/app_backend.dart';
import '../firebase_options.dart';

@pragma('vm:entry-point')
Future<void> backgroundMessage(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  // Private message text is deliberately absent from notification payloads.
}

class LiveServices {
  static final seasonal = ValueNotifier<bool>(false);
  static bool _ready = false;
  static Future<void> initialize() async {
    if (_ready || AppBackend.local) {
      return;
    }
    _ready = true;
    FirebaseMessaging.onBackgroundMessage(backgroundMessage);
    await FirebaseMessaging.instance.setAutoInitEnabled(true);
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);
    await FirebaseRemoteConfig.instance.setDefaults({'seasonal_theme': false});
    await FirebaseRemoteConfig.instance.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 5),
        minimumFetchInterval: Duration.zero,
      ),
    );
    await refreshConfig();
  }

  static Future<String> refreshConfig() async {
    if (AppBackend.local) {
      return 'Remote Config is live-project only; local mode uses safe defaults.';
    }
    try {
      await FirebaseRemoteConfig.instance.fetchAndActivate();
      seasonal.value = FirebaseRemoteConfig.instance.getBool('seasonal_theme');
      return 'Remote Config fetched. Seasonal theme: ${seasonal.value}';
    } catch (_) {
      return 'Config fetch failed. Keeping the last value or default theme.';
    }
  }

  static Future<void> event(String name) async {
    if (AppBackend.local) {
      return;
    }
    try {
      await FirebaseAnalytics.instance.logEvent(name: name);
    } catch (_) {
      /* Telemetry cannot change a completed user action. */
    }
  }

  static Future<void> saveToken(String uid, String? token) async {
    if (token == null || AppBackend.local) {
      return;
    }
    await AppBackend.firestore.doc('users/$uid/devices/android-current').set({
      'token': token,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}

class LiveSession {
  LiveSession(this.uid, {required this.onNotice, required this.onOpen}) {
    if (AppBackend.local) {
      return;
    }
    _foreground = FirebaseMessaging.onMessage.listen((message) {
      onNotice('Your study group has an update.');
    });
    _opened = FirebaseMessaging.onMessageOpenedApp.listen(_open);
    _tokens = FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      LiveServices.saveToken(uid, token).catchError((_) {});
    });
    FirebaseMessaging.instance
        .getInitialMessage()
        .then((message) {
          if (!_disposed && message != null) {
            _open(message);
          }
        })
        .catchError((_) {});
  }
  final String uid;
  final void Function(String) onNotice;
  final void Function(String, int) onOpen;
  StreamSubscription<RemoteMessage>? _foreground, _opened;
  StreamSubscription<String>? _tokens;
  bool _disposed = false;
  void _open(RemoteMessage message) {
    final group = message.data['groupId'];
    if (group != null && RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(group)) {
      onOpen(group, message.data['type'] == 'session' ? 1 : 0);
    }
  }

  void dispose() {
    _disposed = true;
    _foreground?.cancel();
    _opened?.cancel();
    _tokens?.cancel();
  }
}
