import 'dart:math';

import '../models/app_user.dart';

class TeamDrawPlayer {
  const TeamDrawPlayer({
    required this.id,
    required this.name,
    required this.skillLevel,
    this.position,
  });

  final String id;
  final String name;
  final int skillLevel;
  final FootballPosition? position;
}

class DrawnTeam {
  const DrawnTeam({
    required this.number,
    required this.players,
  });

  final int number;
  final List<TeamDrawPlayer> players;

  int get totalSkill =>
      players.fold(0, (total, player) => total + player.skillLevel);
}

abstract final class TeamDrawService {
  static List<DrawnTeam> draw({
    required List<TeamDrawPlayer> players,
    required int teamCount,
    Random? random,
  }) {
    if (teamCount < 2 || teamCount > 4) {
      throw ArgumentError.value(
          teamCount, 'teamCount', 'Must be between 2 and 4.');
    }
    if (players.length < teamCount) {
      throw ArgumentError('There must be at least one player per team.');
    }
    if (players
        .any((player) => player.skillLevel < 1 || player.skillLevel > 5)) {
      throw ArgumentError('Skill levels must be between 1 and 5.');
    }
    if (players.map((player) => player.id).toSet().length != players.length) {
      throw ArgumentError('Player IDs must be unique.');
    }

    final rng = random ?? Random();
    final shuffled = players.toList()..shuffle(rng);
    final tieBreakOrder = {
      for (var index = 0; index < shuffled.length; index++)
        shuffled[index].id: index,
    };
    final groupedPlayers = <String, List<TeamDrawPlayer>>{};
    for (final player in shuffled) {
      final group = _DrawTeamState.positionGroup(player.position) ?? '';
      groupedPlayers.putIfAbsent(group, () => []).add(player);
    }

    final teams = List.generate(teamCount, (_) => _DrawTeamState());
    final largestTeamSize = (players.length + teamCount - 1) ~/ teamCount;
    for (final entry in groupedPlayers.entries) {
      final group = entry.key.isEmpty ? null : entry.key;
      entry.value.sort((a, b) {
        final bySkill = b.skillLevel.compareTo(a.skillLevel);
        return bySkill != 0
            ? bySkill
            : tieBreakOrder[a.id]!.compareTo(tieBreakOrder[b.id]!);
      });

      for (final player in entry.value) {
        final smallestTeamSize =
            teams.map((team) => team.players.length).reduce(min);
        final candidates = teams
            .where(
              (team) =>
                  team.players.length == smallestTeamSize &&
                  team.players.length < largestTeamSize,
            )
            .toList();
        final positionBalancedCandidates = group == null
            ? candidates
            : _teamsWithFewestPlayersInPosition(candidates, group);
        final lowestSkill = positionBalancedCandidates
            .map((team) => team.totalSkill)
            .reduce(min);
        final bestTeams = positionBalancedCandidates
            .where((team) => team.totalSkill == lowestSkill)
            .toList();
        bestTeams[rng.nextInt(bestTeams.length)].players.add(player);
      }
    }

    _balanceSkillWithinPositions(teams);

    return [
      for (var index = 0; index < teams.length; index++)
        DrawnTeam(
            number: index + 1,
            players: List.unmodifiable(teams[index].players)),
    ];
  }
}

List<_DrawTeamState> _teamsWithFewestPlayersInPosition(
  List<_DrawTeamState> teams,
  String group,
) {
  final smallestCount =
      teams.map((team) => team.positionCount(group)).reduce(min);
  return teams
      .where((team) => team.positionCount(group) == smallestCount)
      .toList();
}

void _balanceSkillWithinPositions(List<_DrawTeamState> teams) {
  while (true) {
    final currentCost = teams.fold<int>(
      0,
      (cost, team) => cost + team.totalSkill * team.totalSkill,
    );
    var bestCost = currentCost;
    _DrawTeamState? firstTeam;
    _DrawTeamState? secondTeam;
    var firstPlayerIndex = -1;
    var secondPlayerIndex = -1;

    for (var firstIndex = 0; firstIndex < teams.length; firstIndex++) {
      for (var secondIndex = firstIndex + 1;
          secondIndex < teams.length;
          secondIndex++) {
        final first = teams[firstIndex];
        final second = teams[secondIndex];
        for (var firstPlayer = 0;
            firstPlayer < first.players.length;
            firstPlayer++) {
          for (var secondPlayer = 0;
              secondPlayer < second.players.length;
              secondPlayer++) {
            final firstValue = first.players[firstPlayer];
            final secondValue = second.players[secondPlayer];
            if (_DrawTeamState.positionGroup(firstValue.position) !=
                _DrawTeamState.positionGroup(secondValue.position)) {
              continue;
            }

            final newFirstSkill = first.totalSkill -
                firstValue.skillLevel +
                secondValue.skillLevel;
            final newSecondSkill = second.totalSkill -
                secondValue.skillLevel +
                firstValue.skillLevel;
            final newCost = currentCost -
                first.totalSkill * first.totalSkill -
                second.totalSkill * second.totalSkill +
                newFirstSkill * newFirstSkill +
                newSecondSkill * newSecondSkill;
            if (newCost < bestCost) {
              bestCost = newCost;
              firstTeam = first;
              secondTeam = second;
              firstPlayerIndex = firstPlayer;
              secondPlayerIndex = secondPlayer;
            }
          }
        }
      }
    }

    if (firstTeam == null || secondTeam == null) return;
    final player = firstTeam.players[firstPlayerIndex];
    firstTeam.players[firstPlayerIndex] = secondTeam.players[secondPlayerIndex];
    secondTeam.players[secondPlayerIndex] = player;
  }
}

class _DrawTeamState {
  final List<TeamDrawPlayer> players = [];

  int get totalSkill =>
      players.fold(0, (sum, player) => sum + player.skillLevel);

  int positionCount(String group) =>
      players.where((player) => positionGroup(player.position) == group).length;

  static String? positionGroup(FootballPosition? position) {
    return switch (position) {
      FootballPosition.goleiro => 'goleiro',
      FootballPosition.lateral || FootballPosition.zagueiro => 'defesa',
      FootballPosition.meia => 'meio',
      FootballPosition.atacante => 'ataque',
      null => null,
    };
  }
}
