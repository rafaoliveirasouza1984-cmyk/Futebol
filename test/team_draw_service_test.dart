import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:futebol_racha/models/app_user.dart';
import 'package:futebol_racha/services/team_draw_service.dart';

void main() {
  test('balances team sizes, technical points, and position groups', () {
    final players = [
      const TeamDrawPlayer(
        id: '1',
        name: 'Goleiro A',
        skillLevel: 5,
        position: FootballPosition.goleiro,
      ),
      const TeamDrawPlayer(
        id: '2',
        name: 'Goleiro B',
        skillLevel: 2,
        position: FootballPosition.goleiro,
      ),
      const TeamDrawPlayer(
        id: '3',
        name: 'Defensor A',
        skillLevel: 5,
        position: FootballPosition.zagueiro,
      ),
      const TeamDrawPlayer(
        id: '4',
        name: 'Defensor B',
        skillLevel: 3,
        position: FootballPosition.lateral,
      ),
      const TeamDrawPlayer(
        id: '5',
        name: 'Meia A',
        skillLevel: 4,
        position: FootballPosition.meia,
      ),
      const TeamDrawPlayer(
        id: '6',
        name: 'Meia B',
        skillLevel: 2,
        position: FootballPosition.meia,
      ),
      const TeamDrawPlayer(
        id: '7',
        name: 'Atacante A',
        skillLevel: 4,
        position: FootballPosition.atacante,
      ),
      const TeamDrawPlayer(
        id: '8',
        name: 'Atacante B',
        skillLevel: 3,
        position: FootballPosition.atacante,
      ),
    ];

    final teams = TeamDrawService.draw(
      players: players,
      teamCount: 2,
      random: Random(4),
    );

    expect(teams, hasLength(2));
    expect(teams[0].players, hasLength(4));
    expect(teams[1].players, hasLength(4));
    expect((teams[0].totalSkill - teams[1].totalSkill).abs(),
        lessThanOrEqualTo(2));
    expect(
      teams.expand((team) => team.players).map((player) => player.id).toSet(),
      players.map((player) => player.id).toSet(),
    );
    for (final position in [
      FootballPosition.goleiro,
      FootballPosition.meia,
      FootballPosition.atacante,
    ]) {
      expect(
        teams[0].players.where((player) => player.position == position),
        hasLength(1),
      );
      expect(
        teams[1].players.where((player) => player.position == position),
        hasLength(1),
      );
    }

    final defendersPerTeam = teams
        .map(
          (team) => team.players
              .where(
                (player) =>
                    player.position == FootballPosition.lateral ||
                    player.position == FootballPosition.zagueiro,
              )
              .length,
        )
        .toList();
    expect(defendersPerTeam, [1, 1]);
  });

  test('rejects draws with more teams than confirmed players', () {
    expect(
      () => TeamDrawService.draw(
        players: const [
          TeamDrawPlayer(id: '1', name: 'Jogador', skillLevel: 3),
        ],
        teamCount: 2,
        random: Random(1),
      ),
      throwsArgumentError,
    );
  });

  test('supports two to four teams with balanced team sizes', () {
    final players = List.generate(
      11,
      (index) => TeamDrawPlayer(
        id: '$index',
        name: 'Jogador $index',
        skillLevel: index % 5 + 1,
        position:
            FootballPosition.values[index % FootballPosition.values.length],
      ),
    );

    for (var teamCount = 2; teamCount <= 4; teamCount++) {
      final teams = TeamDrawService.draw(
        players: players,
        teamCount: teamCount,
        random: Random(teamCount),
      );
      final sizes = teams.map((team) => team.players.length);

      expect(sizes.reduce((a, b) => a < b ? a : b), 11 ~/ teamCount);
      expect(
        sizes.reduce((a, b) => a > b ? a : b),
        (11 / teamCount).ceil(),
      );
    }
  });
}
