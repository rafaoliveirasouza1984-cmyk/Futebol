import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/error_translator.dart';
import '../core/utils/formatters.dart';
import '../models/player_statistics.dart';
import '../providers/groups_provider.dart';
import '../providers/partidas_provider.dart';
import '../widgets/responsive_content.dart';

class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  late int _year;
  Future<_SeasonData>? _data;
  String? _dataGroupId;

  @override
  void initState() {
    super.initState();
    _year = DateTime.now().year;
  }

  Future<_SeasonData> _loadData(String groupId) async {
    final repository = ref.read(partidasRepositoryProvider);
    final results = await Future.wait([
      repository.fetchSeasonRanking(groupId, _year),
      repository.fetchSeasonHistory(groupId, _year),
    ]);
    return _SeasonData(
      ranking: results[0] as List<SeasonRankingEntry>,
      history: results[1] as List<SeasonHistoryEntry>,
    );
  }

  void _selectYear(int year) {
    final groupId = ref.read(currentGroupProvider)?.id;
    setState(() {
      _year = year;
      if (groupId != null) {
        _dataGroupId = groupId;
        _data = _loadData(groupId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final group = ref.watch(currentGroupProvider);
    if (group != null && _dataGroupId != group.id) {
      _dataGroupId = group.id;
      _data = _loadData(group.id);
    }
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Estatísticas e rankings'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Artilharia'),
              Tab(text: 'Assistências'),
              Tab(text: 'Notas'),
              Tab(text: 'Histórico'),
            ],
          ),
        ),
        body: ResponsiveContent(
          child: FutureBuilder<_SeasonData>(
            future: _data,
            builder: (context, snapshot) {
              if (group == null) {
                return const Center(
                  child: Text(
                      'Selecione um grupo para consultar as estatísticas.'),
                );
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          translateSupabaseError(snapshot.error!),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => setState(
                            () => _data = _loadData(group.id),
                          ),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Tentar novamente'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final season = snapshot.data!;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Row(
                      children: [
                        const Icon(Icons.event_available_outlined),
                        const SizedBox(width: 8),
                        const Text('Temporada:'),
                        const SizedBox(width: 12),
                        DropdownButton<int>(
                          value: _year,
                          items: [
                            for (var year = DateTime.now().year;
                                year >= DateTime.now().year - 5;
                                year--)
                              DropdownMenuItem(
                                value: year,
                                child: Text('$year'),
                              ),
                          ],
                          onChanged: (year) {
                            if (year != null) _selectYear(year);
                          },
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _RankingList(
                          entries: season.ranking,
                          value: (entry) => entry.gols,
                          suffix: 'gols',
                        ),
                        _RankingList(
                          entries: season.ranking,
                          value: (entry) => entry.assistencias,
                          suffix: 'assistências',
                        ),
                        _RatingRankingList(entries: season.ranking),
                        _SeasonHistoryList(entries: season.history),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SeasonData {
  const _SeasonData({required this.ranking, required this.history});

  final List<SeasonRankingEntry> ranking;
  final List<SeasonHistoryEntry> history;
}

class _RankingList extends StatelessWidget {
  const _RankingList({
    required this.entries,
    required this.value,
    required this.suffix,
  });

  final List<SeasonRankingEntry> entries;
  final int Function(SeasonRankingEntry) value;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final sorted = entries.toList()
      ..sort((a, b) {
        final byValue = value(b).compareTo(value(a));
        return byValue != 0 ? byValue : a.nome.compareTo(b.nome);
      });
    final ranked = sorted.where((entry) => value(entry) > 0).toList();

    if (ranked.isEmpty) {
      return const _StatisticsEmptyState(
        message: 'Ainda não há estatísticas nesta temporada.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: ranked.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = ranked[index];
        return _RankingTile(
          rank: index + 1,
          name: entry.nome,
          value: '${value(entry)} $suffix',
          detail: '${entry.presencas} partidas',
        );
      },
    );
  }
}

class _RatingRankingList extends StatelessWidget {
  const _RatingRankingList({required this.entries});

  final List<SeasonRankingEntry> entries;

  @override
  Widget build(BuildContext context) {
    final ranked = entries.where((entry) => entry.notaMedia != null).toList()
      ..sort((a, b) {
        final byRating = b.notaMedia!.compareTo(a.notaMedia!);
        return byRating != 0 ? byRating : a.nome.compareTo(b.nome);
      });

    if (ranked.isEmpty) {
      return const _StatisticsEmptyState(
        message: 'Ainda não há notas pós-jogo nesta temporada.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: ranked.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = ranked[index];
        return _RankingTile(
          rank: index + 1,
          name: entry.nome,
          value: entry.notaMedia!.toStringAsFixed(1),
          detail: '${entry.presencas} partidas',
        );
      },
    );
  }
}

class _RankingTile extends StatelessWidget {
  const _RankingTile({
    required this.rank,
    required this.name,
    required this.value,
    required this.detail,
  });

  final int rank;
  final String name;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Text('$rank')),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(detail),
        trailing: Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
        ),
      ),
    );
  }
}

class _SeasonHistoryList extends StatelessWidget {
  const _SeasonHistoryList({required this.entries});

  final List<SeasonHistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    final matches = <String, List<SeasonHistoryEntry>>{};
    for (final entry in entries) {
      matches.putIfAbsent(entry.partidaId, () => []).add(entry);
    }

    if (matches.isEmpty) {
      return const _StatisticsEmptyState(
        message: 'Ainda não há partidas finalizadas nesta temporada.',
      );
    }

    final groups = matches.values.toList();
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: groups.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final match = groups[index];
        final first = match.first;
        return Card(
          child: ExpansionTile(
            title: Text(
              first.local,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(AppFormatters.formatDataHora(first.dataHora)),
            children: [
              for (final player in match)
                ListTile(
                  dense: true,
                  title: Text(player.nome),
                  subtitle: Text(
                    player.participou
                        ? '${player.gols} gols • ${player.assistencias} assistências'
                        : 'Não compareceu',
                  ),
                  trailing: player.notaMedia == null || !player.participou
                      ? null
                      : Text(
                          player.notaMedia!.toStringAsFixed(1),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StatisticsEmptyState extends StatelessWidget {
  const _StatisticsEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
