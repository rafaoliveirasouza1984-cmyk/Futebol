import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/team_draw_service.dart';

Future<List<DrawnTeam>?> showTeamDrawSetupDialog(
  BuildContext context,
  List<TeamDrawPlayer> players,
) {
  return showDialog<List<DrawnTeam>>(
    context: context,
    builder: (_) => _TeamDrawSetupDialog(players: players),
  );
}

Future<void> showDrawnTeamsDialog(
  BuildContext context,
  List<DrawnTeam> teams,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _DrawnTeamsDialog(teams: teams),
  );
}

class _TeamDrawSetupDialog extends StatefulWidget {
  const _TeamDrawSetupDialog({required this.players});

  final List<TeamDrawPlayer> players;

  @override
  State<_TeamDrawSetupDialog> createState() => _TeamDrawSetupDialogState();
}

class _TeamDrawSetupDialogState extends State<_TeamDrawSetupDialog> {
  final Map<String, int> _ratings = {};
  int _teamCount = 2;

  void _draw() {
    final teams = TeamDrawService.draw(
      teamCount: _teamCount,
      players: [
        for (final player in widget.players)
          TeamDrawPlayer(
            id: player.id,
            name: player.name,
            position: player.position,
            skillLevel: _ratings[player.id]!,
          ),
      ],
    );
    Navigator.of(context).pop(teams);
  }

  @override
  Widget build(BuildContext context) {
    final tooFewPlayers = widget.players.length < _teamCount;
    final missingRatings = _ratings.length < widget.players.length;
    final screenSize = MediaQuery.sizeOf(context);

    return AlertDialog(
      title: const Text('Sortear times'),
      content: SizedBox(
        width: math.min(440.0, math.max(0.0, screenSize.width - 48)),
        height: math.min(440.0, math.max(0.0, screenSize.height - 200)),
        child: Column(
          children: [
            DropdownButtonFormField<int>(
              initialValue: _teamCount,
              decoration:
                  const InputDecoration(labelText: 'Quantidade de times'),
              items: [
                for (var count = 2; count <= 4; count++)
                  DropdownMenuItem(
                    value: count,
                    child: Text('$count times'),
                  ),
              ],
              onChanged: (count) {
                if (count != null) setState(() => _teamCount = count);
              },
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Dê uma nota técnica de 1 (iniciante) a 5 (avançado) '
                'para cada confirmado.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (tooFewPlayers)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'São necessários ao menos $_teamCount confirmados.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.separated(
                itemCount: widget.players.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final player = widget.players[index];
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      player.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(player.position?.label ?? 'Sem posição'),
                    trailing: SizedBox(
                      width: 82,
                      child: Tooltip(
                        message: 'Nível técnico de ${player.name}',
                        child: DropdownButton<int>(
                          value: _ratings[player.id],
                          hint: const Text('Nota'),
                          isExpanded: true,
                          items: [
                            for (var rating = 1; rating <= 5; rating++)
                              DropdownMenuItem(
                                value: rating,
                                child: Text('$rating'),
                              ),
                          ],
                          onChanged: (rating) {
                            if (rating != null) {
                              setState(() => _ratings[player.id] = rating);
                            }
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: tooFewPlayers || missingRatings ? null : _draw,
          icon: const Icon(Icons.shuffle),
          label: const Text('Sortear'),
        ),
      ],
    );
  }
}

class _DrawnTeamsDialog extends StatelessWidget {
  const _DrawnTeamsDialog({required this.teams});

  final List<DrawnTeam> teams;

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    return AlertDialog(
      title: const Text('Times sorteados'),
      content: SizedBox(
        width: math.min(440.0, math.max(0.0, screenSize.width - 48)),
        height: math.min(440.0, math.max(0.0, screenSize.height - 200)),
        child: Column(
          children: [
            Text(
              'O resultado não será salvo na partida.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.separated(
                itemCount: teams.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final team = teams[index];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Time ${team.number} • ${team.totalSkill} pontos',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          for (final player in team.players)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                '${player.name} • '
                                '${player.position?.label ?? 'Sem posição'} • '
                                'Nível ${player.skillLevel}/5',
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}
