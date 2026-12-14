import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/auth_provider.dart';
import '../../screens/auth_screen.dart';
import '../../screens/blocked_account_screen.dart';
import '../../screens/home_screen.dart';
import '../../screens/group_management_screen.dart';
import '../../screens/join_group_screen.dart';
import '../../screens/partida_detail_screen.dart';
import '../../screens/payments_screen.dart';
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
  static const String payments = '/payments';
  static const String joinGroup = '/join-group';
  static const String joinGroupWithToken = '/join-group/:token';
  static const String partida = '/partida/:id';

  static final _inviteCodePattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static String partidaPath(String id) => '/partida/$id';

  static String? inviteCodeFromPath(String? path) {
    if (path == null) return null;
    final uri = Uri.tryParse(path);
    if (uri == null ||
        uri.hasScheme ||
        uri.hasAuthority ||
        uri.pathSegments.length != 2 ||
        uri.pathSegments.first != joinGroup.substring(1)) {
      return null;
    }

    final code = uri.pathSegments.last;
    return _inviteCodePattern.hasMatch(code) ? code : null;
  }

  static String? joinGroupPath(String? code) {
    if (code == null || !_inviteCodePattern.hasMatch(code)) return null;
    return '$joinGroup/$code';
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ref.watch(routerRefreshNotifierProvider);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final location = state.matchedLocation;
      final path = state.uri.path;

      switch (authState.status) {
        case AuthStatus.initializing:
          if (path == AppRoutes.joinGroup ||
              path.startsWith('${AppRoutes.joinGroup}/')) {
            return null;
          }
          return location == AppRoutes.splash ? null : AppRoutes.splash;
        case AuthStatus.unauthenticated:
          if (location == AppRoutes.login) return null;
          return Uri(
            path: AppRoutes.login,
            queryParameters: {'redirect': state.uri.toString()},
          ).toString();
        case AuthStatus.blocked:
          return location == AppRoutes.blocked ? null : AppRoutes.blocked;
        case AuthStatus.authenticated:
          final pendingInvitePath =
              AppRoutes.joinGroupPath(authState.pendingInviteCode);
          if (pendingInvitePath != null &&
              !path.startsWith('${AppRoutes.joinGroup}/')) {
            return pendingInvitePath;
          }
          if (location == AppRoutes.splash ||
              location == AppRoutes.login ||
              location == AppRoutes.blocked) {
            final redirect = state.uri.queryParameters['redirect'];
            if (location == AppRoutes.login &&
                redirect != null &&
                redirect.startsWith('/') &&
                !redirect.startsWith('//')) {
              return redirect;
            }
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
        builder: (context, state) => AuthScreen(
          pendingInviteCode: AppRoutes.inviteCodeFromPath(
            state.uri.queryParameters['redirect'],
          ),
        ),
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
        path: AppRoutes.payments,
        builder: (context, state) => const PaymentsScreen(),
      ),
      GoRoute(
        path: AppRoutes.joinGroup,
        builder: (context, state) => const JoinGroupScreen(),
      ),
      GoRoute(
        path: AppRoutes.joinGroupWithToken,
        builder: (context, state) => JoinGroupScreen(
          initialCode: state.pathParameters['token'],
        ),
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
