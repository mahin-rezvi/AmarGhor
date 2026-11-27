import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api.dart';

class PushNotifications {
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _senderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const _storageBucket =
      String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
  static const _measurementId =
      String.fromEnvironment('FIREBASE_MEASUREMENT_ID');
  static const _vapidKey = String.fromEnvironment('FIREBASE_VAPID_KEY');
  static bool _registered = false;

  static bool get isConfigured =>
      _apiKey.isNotEmpty &&
      _appId.isNotEmpty &&
      _senderId.isNotEmpty &&
      _projectId.isNotEmpty;

  static Future<void> register(AmarGhorApi api) async {
    if (_registered ||
        !isConfigured ||
        (!kIsWeb && defaultTargetPlatform != TargetPlatform.android)) {
      return;
    }
    try {
      final options = FirebaseOptions(
        apiKey: _apiKey,
        appId: _appId,
        messagingSenderId: _senderId,
        projectId: _projectId,
        authDomain: _authDomain.isEmpty ? null : _authDomain,
        storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
        measurementId: _measurementId.isEmpty ? null : _measurementId,
      );
      if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: options);
      final messaging = FirebaseMessaging.instance;
      final permission = await messaging.requestPermission(
          alert: true, badge: true, sound: true);
      if (permission.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await messaging.getToken(
          vapidKey: kIsWeb && _vapidKey.isNotEmpty ? _vapidKey : null);
      if (token != null && token.isNotEmpty) {
        await api.saveDeviceToken(token, kIsWeb ? 'web' : 'android');
        _registered = true;
      }
    } catch (_) {
      // Push remains optional until Firebase client and server credentials are configured.
    }
  }
}
