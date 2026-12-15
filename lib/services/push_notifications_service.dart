import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/env_config.dart';

class PushNotificationsService {
  PushNotificationsService._();

  static bool _initialized = false;
  static String? _registeredUserId;
  static String? _registeredToken;
  static StreamSubscription<String>? _tokenRefreshSubscription;
  static Future<void>? _registration;

  static bool get isInitialized => _initialized;

  static Future<bool> initialize() async {
    if (_initialized) return true;

    final options = _firebaseOptions;
    if (options == null) {
      debugPrint(
        'Push notifications are disabled until Firebase client settings are '
        'configured.',
      );
      return false;
    }

    await Firebase.initializeApp(options: options);
    _initialized = true;
    return true;
  }

  static FirebaseOptions? get _firebaseOptions {
    final platformAppId = switch (defaultTargetPlatform) {
      TargetPlatform.android => EnvConfig.firebaseAndroidAppId,
      TargetPlatform.iOS => EnvConfig.firebaseIosAppId,
      _ => '',
    };
    final apiKey = EnvConfig.firebaseApiKey;
    final projectId = EnvConfig.firebaseProjectId;
    final senderId = EnvConfig.firebaseMessagingSenderId;

    if (platformAppId.isEmpty ||
        apiKey.isEmpty ||
        projectId.isEmpty ||
        senderId.isEmpty ||
        (defaultTargetPlatform == TargetPlatform.iOS &&
            EnvConfig.firebaseIosBundleId.isEmpty)) {
      return null;
    }

    return FirebaseOptions(
      apiKey: apiKey,
      appId: platformAppId,
      messagingSenderId: senderId,
      projectId: projectId,
      iosBundleId: defaultTargetPlatform == TargetPlatform.iOS
          ? EnvConfig.firebaseIosBundleId
          : null,
    );
  }

  static Future<void> registerForUser(String userId) async {
    if (!_initialized || _registeredUserId == userId) return;
    final pendingRegistration = _registration;
    if (pendingRegistration != null) {
      await pendingRegistration;
      if (_registeredUserId == userId) return;
    }

    final registration = _register(userId);
    _registration = registration;
    try {
      await registration;
    } finally {
      if (identical(_registration, registration)) _registration = null;
    }
  }

  static Future<void> _register(String userId) async {
    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;

    final firstRegistration = Completer<String>();
    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = messaging.onRegistered.listen(
      (token) {
        if (!firstRegistration.isCompleted) {
          firstRegistration.complete(token);
          return;
        }
        unawaited(
          _saveToken(userId, token).then<void>((_) {
            _registeredToken = token;
          }).catchError((Object error) {
            _reportTokenError(error);
          }),
        );
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!firstRegistration.isCompleted) {
          firstRegistration.completeError(error, stackTrace);
        } else {
          _reportTokenError(error, stackTrace);
        }
      },
    );

    late final String token;
    try {
      await messaging.register();
      token = await firstRegistration.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw TimeoutException(
          'Firebase did not provide a device registration ID.',
        ),
      );
    } catch (_) {
      await _tokenRefreshSubscription?.cancel();
      _tokenRefreshSubscription = null;
      rethrow;
    }

    await _saveToken(userId, token);
    _registeredToken = token;
    _registeredUserId = userId;
  }

  static void _reportTokenError(Object error, [StackTrace? stackTrace]) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'push notifications',
        context: ErrorDescription('while saving a refreshed FCM token'),
      ),
    );
  }

  static Future<void> _saveToken(String userId, String token) async {
    if (Supabase.instance.client.auth.currentUser?.id != userId) return;

    final platform = switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => null,
    };
    if (platform == null) return;

    await Supabase.instance.client.from('user_push_tokens').upsert(
      {
        'token': token,
        'usuario_id': userId,
        'plataforma': platform,
        'atualizado_em': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'token',
    );
  }

  static Future<void> unregisterDevice(String userId) async {
    await _registration;
    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;

    if (_initialized &&
        _registeredUserId == userId &&
        Supabase.instance.client.auth.currentUser?.id == userId) {
      final token = _registeredToken;
      if (token != null) {
        await Supabase.instance.client
            .from('user_push_tokens')
            .delete()
            .eq('token', token)
            .eq('usuario_id', userId);
      }
      await FirebaseMessaging.instance.unregister();
    }
    _registeredUserId = null;
    _registeredToken = null;
  }

  static Stream<RemoteMessage> get foregroundMessages =>
      FirebaseMessaging.onMessage;

  static Stream<RemoteMessage> get openedMessages =>
      FirebaseMessaging.onMessageOpenedApp;

  static Future<RemoteMessage?> getInitialMessage() =>
      FirebaseMessaging.instance.getInitialMessage();
}
