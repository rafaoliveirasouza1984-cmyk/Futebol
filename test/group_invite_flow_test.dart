import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:futebol_racha/core/router/app_router.dart';
import 'package:futebol_racha/models/app_user.dart';
import 'package:futebol_racha/providers/auth_provider.dart';
import 'package:futebol_racha/providers/groups_provider.dart';
import 'package:futebol_racha/repositories/groups_repository.dart';
import 'package:futebol_racha/screens/join_group_screen.dart';

const _inviteCode = '11111111-2222-3333-4444-555555555555';

class _AuthenticatedController extends AuthController {
  @override
  AppAuthState build() => const AppAuthState.authenticated(
        AppUser(
          id: 'user-1',
          nome: 'Jogador',
          role: UserRole.mensalista,
          ativo: true,
        ),
        pendingInviteCode: _inviteCode,
      );
}

class _FakeGroupsRepository extends Fake implements GroupsRepository {
  String? joinedCode;

  @override
  Future<String> joinWithInvite(String code) async {
    joinedCode = code;
    return 'group-1';
  }
}

void main() {
  test('extracts only valid invitation codes from local redirect paths', () {
    expect(
      AppRoutes.inviteCodeFromPath('/join-group/$_inviteCode'),
      _inviteCode,
    );
    expect(
      AppRoutes.inviteCodeFromPath(
          'https://example.com/join-group/$_inviteCode'),
      isNull,
    );
    expect(AppRoutes.inviteCodeFromPath('/join-group/not-a-code'), isNull);
  });

  testWidgets('automatically joins after authentication', (tester) async {
    final repository = _FakeGroupsRepository();
    final router = GoRouter(
      initialLocation: '/join-group/$_inviteCode',
      routes: [
        GoRoute(
          path: AppRoutes.joinGroupWithToken,
          builder: (context, state) => JoinGroupScreen(
            initialCode: state.pathParameters['token'],
          ),
        ),
        GoRoute(
          path: AppRoutes.home,
          builder: (context, state) =>
              const Scaffold(body: Text('Home after invite')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_AuthenticatedController.new),
          groupsRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.joinedCode, _inviteCode);
    expect(find.text('Home after invite'), findsOneWidget);
  });
}
