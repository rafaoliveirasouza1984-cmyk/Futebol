import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futebol_racha/models/app_user.dart';
import 'package:futebol_racha/providers/auth_provider.dart';
import 'package:futebol_racha/screens/auth_screen.dart';

class _UnauthenticatedController extends AuthController {
  @override
  AppAuthState build() => const AppAuthState.unauthenticated();
}

void main() {
  testWidgets('signup offers the available football positions', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_UnauthenticatedController.new),
        ],
        child: const MaterialApp(home: AuthScreen()),
      ),
    );

    await tester.tap(find.text('Ainda não tem conta? Cadastre-se'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<FootballPosition>));
    await tester.pumpAndSettle();

    for (final position in FootballPosition.values) {
      expect(find.text(position.label), findsOneWidget);
    }
  });
}
