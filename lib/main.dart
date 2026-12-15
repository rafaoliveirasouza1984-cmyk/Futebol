import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/env_config.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'services/push_notifications_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  await EnvConfig.load();

  if (!EnvConfig.isConfigured) {
    runApp(const _MissingConfigApp());
    return;
  }

  await Supabase.initialize(
    url: EnvConfig.supabaseUrl,
    publishableKey: EnvConfig.supabaseAnonKey,
  );

  runApp(const ProviderScope(child: RachaApp()));
}

final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
final _partidaIdPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

class RachaApp extends ConsumerStatefulWidget {
  const RachaApp({super.key});

  @override
  ConsumerState<RachaApp> createState() => _RachaAppState();
}

class _RachaAppState extends ConsumerState<RachaApp> {
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  String? _pendingNotificationPartidaId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initializePushNotifications());
    });
  }

  Future<void> _initializePushNotifications() async {
    try {
      if (!await PushNotificationsService.initialize() || !mounted) return;

      _foregroundSubscription =
          PushNotificationsService.foregroundMessages.listen(_showNotification);
      _openedSubscription =
          PushNotificationsService.openedMessages.listen(_openNotification);
      final message = await PushNotificationsService.getInitialMessage();
      if (!mounted) return;
      if (message != null) _openNotification(message);

      final authState = ref.read(authControllerProvider);
      final user = authState.user;
      if (authState.status == AuthStatus.authenticated && user != null) {
        unawaited(_registerPushToken(user.id));
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'push notifications',
          context: ErrorDescription('while initializing Firebase'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _foregroundSubscription?.cancel();
    _openedSubscription?.cancel();
    super.dispose();
  }

  void _showNotification(RemoteMessage message) {
    final notification = message.notification;
    final title = notification?.title ?? 'Nova partida';
    final body = notification?.body ?? 'Uma nova partida foi criada no grupo.';
    _scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text('$title: $body'),
        action: SnackBarAction(
          label: 'Abrir',
          onPressed: () => _openNotification(message),
        ),
      ),
    );
  }

  void _openNotification(RemoteMessage message) {
    final partidaId = message.data['partida_id'];
    if (partidaId is! String || !_partidaIdPattern.hasMatch(partidaId)) return;
    if (ref.read(authControllerProvider).status == AuthStatus.initializing) {
      _pendingNotificationPartidaId = partidaId;
      return;
    }
    _navigateToPartida(partidaId);
  }

  void _navigateToPartida(String partidaId) {
    ref.read(appRouterProvider).go(AppRoutes.partidaPath(partidaId));
  }

  Future<void> _registerPushToken(String userId) async {
    try {
      await PushNotificationsService.registerForUser(userId);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'push notifications',
          context: ErrorDescription('while registering this device'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AppAuthState>(authControllerProvider, (previous, next) {
      final user = next.status == AuthStatus.authenticated ? next.user : null;
      if (user != null) unawaited(_registerPushToken(user.id));
      final pendingPartidaId = _pendingNotificationPartidaId;
      if (next.status != AuthStatus.initializing && pendingPartidaId != null) {
        _pendingNotificationPartidaId = null;
        _navigateToPartida(pendingPartidaId);
      }
    });
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      scaffoldMessengerKey: _scaffoldMessengerKey,
      title: 'VamoFut',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}

class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.settings_suggest_outlined,
                      size: 48,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Configuração do Supabase ausente',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Defina SUPABASE_URL e SUPABASE_ANON_KEY no arquivo .env '
                      'ou via --dart-define ao executar o aplicativo.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
