import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/auth_provider.dart';
import '../../screens/auth_screen.dart';
import '../../screens/blocked_account_screen.dart';
import '../../screens/home_screen.dart';
import '../../screens/group_management_screen.dart';
import '../../screens/partida_detail_screen.dart';
import '../../screens/profile_screen.dart';
import '../../screens/splash_screen.dart';
import '../../screens/statistics_screen.dart';

abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String blocked = '/blocked';
  static const String home = '/home';
  static const String profile = '/profile';
  static const String statistics = '/statistics';
  static const String groups = '/groups';
  static const String partida = '/partida/:id';

  static String partidaPath(String id) => '/partida/$id';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ref.watch(routerRefreshNotifierProvider);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final location = state.matchedLocation;

      switch (authState.status) {
        case AuthStatus.initializing:
          return location == AppRoutes.splash ? null : AppRoutes.splash;
        case AuthStatus.unauthenticated:
          return location == AppRoutes.login ? null : AppRoutes.login;
        case AuthStatus.blocked:
          return location == AppRoutes.blocked ? null : AppRoutes.blocked;
        case AuthStatus.authenticated:
          if (location == AppRoutes.splash ||
              location == AppRoutes.login ||
              location == AppRoutes.blocked) {
            return AppRoutes.home;
          }
          return null;
      }
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: AppRoutes.blocked,
        builder: (context, state) => const BlockedAccountScreen(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.statistics,
        builder: (context, state) => const StatisticsScreen(),
      ),
      GoRoute(
        path: AppRoutes.groups,
        builder: (context, state) => const GroupManagementScreen(),
      ),
      GoRoute(
        path: AppRoutes.partida,
        builder: (context, state) {
          final partidaId = state.pathParameters['id']!;
          return PartidaDetailScreen(partidaId: partidaId);
        },
      ),
    ],
  );
});
