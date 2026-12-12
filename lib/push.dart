import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'api.dart';

/// Phone push through Firebase Cloud Messaging, for when the app is closed or in the background.
/// Needs the Firebase config files (ios/Runner/GoogleService-Info.plist, android/app/google-services.json);
/// without them this does nothing and the app keeps in-app and live notifications.
class Push {
  Push._();
  static final instance = Push._();

  bool _ready = false;
  String? _token;
  StreamSubscription<String>? _refresh;

  /// Opened from a push: the notification's id and its link (as on the website), for the app to show.
  final opened = StreamController<({String id, String link})>.broadcast();

  void _open(RemoteMessage m) => opened.add((id: '${m.data['id'] ?? ''}', link: '${m.data['link'] ?? ''}'));

  Future<bool> _init() async {
    if (_ready) return true;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      // In the foreground the live connection already shows new notifications in the app.
      await messaging.setForegroundNotificationPresentationOptions(alert: false, badge: false, sound: false);
      FirebaseMessaging.onMessageOpenedApp.listen(_open);
      final initial = await messaging.getInitialMessage();
      if (initial != null) scheduleMicrotask(() => _open(initial));
      _ready = true;
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  /// After sign-in: ask permission once, then register this phone for the signed-in account.
  Future<void> register(Api api) async {
    // Screenshot runs build with E2E_NO_PUSH so the iOS permission prompt does not cover the screens.
    if (const bool.fromEnvironment('E2E_NO_PUSH')) return;
    if (!api.hasSession || !await _init()) return;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      if (Platform.isIOS) {
        // The Firebase token needs Apple's push token first; it can take a moment after permission.
        for (var i = 0; i < 10 && await messaging.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
      // onRegistered gives the token now and again whenever Firebase replaces it.
      await _refresh?.cancel();
      _refresh = messaging.onRegistered.listen((t) => _send(api, t));
      await messaging.register();
    } catch (_) {}
  }

  Future<void> _send(Api api, String token) async {
    if (!api.hasSession) return;
    _token = token;
    try {
      await api.send('POST', '/notifications/devices', body: {'token': token, 'platform': Platform.isIOS ? 'ios' : 'android'});
    } catch (_) {}
  }

  /// Before sign-out: this phone stops getting the account's pushes.
  Future<void> unregister(Api api) async {
    final token = _token;
    await _refresh?.cancel();
    _refresh = null;
    if (token == null) return;
    try {
      await api.send('DELETE', '/notifications/devices', body: {'token': token});
    } catch (_) {}
    try {
      await FirebaseMessaging.instance.unregister();
    } catch (_) {}
    _token = null;
  }
}
