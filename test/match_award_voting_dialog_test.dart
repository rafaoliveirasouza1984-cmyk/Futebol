import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:futebol_racha/models/player_statistics.dart';
import 'package:futebol_racha/widgets/match_statistics_dialogs.dart';

void main() {
  testWidgets('submits optional awards and limits Xerifao to defenders', (
    tester,
  ) async {
    List<Map<String, dynamic>>? submittedRatings;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                submittedRatings = await showPlayerRatingsDialog(
                  context,
                  players: const [
                    MatchPlayerStatistics(
                      inscricaoId: 'player-1',
                      nome: 'Ana',
                      estatisticasRegistradas: true,
                      participou: true,
                      gols: 0,
                      assistencias: 0,
                      minhaNota: 8,
                    ),
                    MatchPlayerStatistics(
                      inscricaoId: 'player-2',
                      nome: 'Bruno',
                      estatisticasRegistradas: true,
                      participou: true,
                      gols: 0,
                      assistencias: 0,
                      minhaNota: 7,
                    ),
                  ],
                  defenderInscriptionIds: const ['player-2'],
                );
              },
              child: const Text('Open ratings'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open ratings'));
    await tester.pumpAndSettle();

    final awardDropdowns = find.byType(DropdownButtonFormField<String>);
    expect(awardDropdowns, findsNWidgets(2));

    await tester.tap(awardDropdowns.at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana').last);
    await tester.pumpAndSettle();

    await tester.tap(awardDropdowns.at(1));
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsNWidgets(2));
    expect(find.text('Bruno').last, findsOneWidget);
    await tester.tap(find.text('Bruno').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Enviar avaliações'));
    await tester.pumpAndSettle();

    expect(submittedRatings, isNotNull);
    expect(submittedRatings, hasLength(2));
    expect(submittedRatings![0]['bola_murcha'], isTrue);
    expect(submittedRatings![0]['xerifao'], isFalse);
    expect(submittedRatings![1]['bola_murcha'], isFalse);
    expect(submittedRatings![1]['xerifao'], isTrue);
  });
}
