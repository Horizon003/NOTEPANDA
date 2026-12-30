import 'package:firebase_app_check/firebase_app_check.dart';
import '../features/auth/presentation/splash_welcome_screens.dart';
import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/firebase/firebase_options.dart';
import '../core/storage/local_store.dart';
import 'app.dart';
import '../features/study_progress/study_notifications.dart';
import 'providers.dart';
import '../features/notifications/push_service.dart';

/// Initialise only what the first frame needs. No artificial delay.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(debugShowCheckedModeBanner: false, home: SplashScreen()),
  );
  PushService.instance.initialize();
  // Firebase, preferences and Hive are independent: start them together so
  // cold start waits for the slowest one instead of the sum of all three.
  Future<bool> firebase() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // Enable after registering the signed Android build in Firebase.
      if (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          const bool.fromEnvironment('ENABLE_APP_CHECK')) {
        try {
          await FirebaseAppCheck.instance.activate(
            androidProvider: AndroidProvider.playIntegrity,
          );
        } catch (_) {
          debugPrint(
            'App Check initialization failed. Check Play Integrity registration.',
          );
        }
      }
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('Firebase init failed: $e');
      return false;
    }
  }

  final results = await Future.wait<Object?>([
    firebase(),
    SharedPreferences.getInstance(),
    Boxes.init(),
  ]);
  unawaited(StudyNotificationScheduler.instance.initialize());
  final prefs = results[1] as SharedPreferences;
  if (!kIsWeb && prefs.getBool('planner.permission.requested') != true) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await prefs.setBool('planner.permission.requested', true);
      await StudyNotificationScheduler.instance.requestPermission();
    });
  }
  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(results[1] as SharedPreferences),
        firebaseReadyProvider.overrideWithValue(results[0] as bool),
      ],
      child: const HyzenApp(),
    ),
  );
}
