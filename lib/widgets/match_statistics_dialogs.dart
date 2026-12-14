import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/inscricao.dart';
import '../models/player_statistics.dart';

class AbsenceDialogResult {
  const AbsenceDialogResult({required this.motivo, this.detalhe});

  final String motivo;
  final String? detalhe;
}

Future<AbsenceDialogResult?> showAbsenceReasonDialog(
  BuildContext context, {
  MatchAbsence? currentAbsence,
}) {
  return showDialog<AbsenceDialogResult>(
    context: context,
    builder: (_) => _AbsenceReasonDialog(currentAbsence: currentAbsence),
  );
}

class _AbsenceReasonDialog extends StatefulWidget {
  const _AbsenceReasonDialog({this.currentAbsence});

  final MatchAbsence? currentAbsence;

  @override
  State<_AbsenceReasonDialog> createState() => _AbsenceReasonDialogState();
}

class _AbsenceReasonDialogState extends State<_AbsenceReasonDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _detailController;
  late String _reason;

  @override
  void initState() {
    super.initState();
    _reason = widget.currentAbsence?.motivo ?? 'trabalho';
    _detailController =
        TextEditingController(text: widget.currentAbsence?.detalhe ?? '');
  }

  @override
  void dispose() {
    _detailController.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      AbsenceDialogResult(
        motivo: _reason,
        detalhe: _reason == 'outro' ? _detailController.text.trim() : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Informar ausência'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'A vaga será liberada e, se houver fila, o próximo mensalista '
              'será promovido.',
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _reason,
              decoration: const InputDecoration(labelText: 'Motivo'),
              items: const [
                DropdownMenuItem(
                  value: 'trabalho',
                  child: Text('Trabalho'),
                ),
                DropdownMenuItem(
                  value: 'pessoal_familia',
                  child: Text('Pessoal/Família'),
                ),
                DropdownMenuItem(
                  value: 'outro',
                  child: Text('Outro motivo'),
                ),
                DropdownMenuItem(
                  value: 'sem_motivo',
                  child: Text('Sem motivo'),
                ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _reason = value);
              },
            ),
            if (_reason == 'outro') ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _detailController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 160,
                decoration: const InputDecoration(
                  labelText: 'Qual é o motivo?',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Informe o motivo.'
                    : null,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Confirmar ausência'),
        ),
      ],
    );
  }
}

Future<List<Map<String, dynamic>>?> showMatchStatisticsDialog(
  BuildContext context, {
  required List<Inscricao> players,
  required List<MatchPlayerStatistics> existingStatistics,
  bool liveGoalsRecorded = false,
}) {
  return showDialog<List<Map<String, dynamic>>>(
    context: context,
    builder: (_) => _MatchStatisticsDialog(
      players: players,
      existingStatistics: existingStatistics,
      liveGoalsRecorded: liveGoalsRecorded,
    ),
  );
}

class _MatchStatisticsDialog extends StatefulWidget {
  const _MatchStatisticsDialog({
    required this.players,
    required this.existingStatistics,
    required this.liveGoalsRecorded,
  });

  final List<Inscricao> players;
  final List<MatchPlayerStatistics> existingStatistics;
  final bool liveGoalsRecorded;

  @override
  State<_MatchStatisticsDialog> createState() => _MatchStatisticsDialogState();
}

class _MatchStatisticsDialogState extends State<_MatchStatisticsDialog> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _goals = {};
  final Map<String, TextEditingController> _assists = {};
  final Map<String, bool> _participated = {};

  @override
  void initState() {
    super.initState();
    final existing = {
      for (final item in widget.existingStatistics) item.inscricaoId: item,
    };
    final hasSavedStatistics =
        widget.existingStatistics.any((item) => item.estatisticasRegistradas);
    for (final player in widget.players) {
      final stats = existing[player.id];
      _goals[player.id] =
          TextEditingController(text: (stats?.gols ?? 0).toString());
      _assists[player.id] =
          TextEditingController(text: (stats?.assistencias ?? 0).toString());
      _participated[player.id] =
          hasSavedStatistics ? stats?.participou ?? true : true;
    }
  }

  @override
  void dispose() {
    for (final controller in _goals.values) {
      controller.dispose();
    }
    for (final controller in _assists.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validateCount(String? value) {
    final count = int.tryParse(value ?? '');
    if (count == null || count < 0) {
      return 'Use um número igual ou maior que 0.';
    }
    return null;
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop([
      for (final player in widget.players)
        {
          'inscricao_id': player.id,
          'participou': _participated[player.id] ?? false,
          'gols': (_participated[player.id] ?? false)
              ? (int.tryParse(_goals[player.id]!.text) ?? 0)
              : 0,
          'assistencias': (_participated[player.id] ?? false)
              ? (int.tryParse(_assists[player.id]!.text) ?? 0)
              : 0,
        },
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final width = math.max(0.0, MediaQuery.sizeOf(context).width - 48);
    final height = math.min(
      MediaQuery.sizeOf(context).height * 0.72,
      620.0,
    );
    return AlertDialog(
      title: const Text('Estatísticas da partida'),
      content: SizedBox(
        width: math.min(520.0, width),
        height: height,
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Text(
                widget.liveGoalsRecorded
                    ? 'Marque quem participou. Gols e assistências são '
                        'preenchidos pelos eventos ao vivo.'
                    : 'Marque quem participou e informe os gols e assistências.',
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: widget.players.length,
                  itemBuilder: (context, index) {
                    final player = widget.players[index];
                    final participated = _participated[player.id] ?? true;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text(player.nomeParticipante),
                              value: participated,
                              onChanged: (value) => setState(
                                () => _participated[player.id] = value ?? false,
                              ),
                            ),
                            if (widget.liveGoalsRecorded)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  'Gols: ${_goals[player.id]!.text} • '
                                  'Assistências: ${_assists[player.id]!.text}',
                                ),
                              )
                            else
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _goals[player.id],
                                      enabled: participated,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Gols',
                                        isDense: true,
                                      ),
                                      validator: _validateCount,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _assists[player.id],
                                      enabled: participated,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Assistências',
                                        isDense: true,
                                      ),
                                      validator: _validateCount,
                                    ),
                                  ),
                                ],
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
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

Future<List<Map<String, dynamic>>?> showPlayerRatingsDialog(
  BuildContext context, {
  required List<MatchPlayerStatistics> players,
  required List<String> defenderInscriptionIds,
  String? initialBolaMurchaInscriptionId,
  String? initialXerifaoInscriptionId,
}) {
  return showDialog<List<Map<String, dynamic>>>(
    context: context,
    builder: (_) => _PlayerRatingsDialog(
      players: players,
      defenderInscriptionIds: defenderInscriptionIds,
      initialBolaMurchaInscriptionId: initialBolaMurchaInscriptionId,
      initialXerifaoInscriptionId: initialXerifaoInscriptionId,
    ),
  );
}

class _PlayerRatingsDialog extends StatefulWidget {
  const _PlayerRatingsDialog({
    required this.players,
    required this.defenderInscriptionIds,
    this.initialBolaMurchaInscriptionId,
    this.initialXerifaoInscriptionId,
  });

  final List<MatchPlayerStatistics> players;
  final List<String> defenderInscriptionIds;
  final String? initialBolaMurchaInscriptionId;
  final String? initialXerifaoInscriptionId;

  @override
  State<_PlayerRatingsDialog> createState() => _PlayerRatingsDialogState();
}

class _PlayerRatingsDialogState extends State<_PlayerRatingsDialog> {
  final Map<String, int?> _ratings = {};
  String? _bolaMurchaInscriptionId;
  String? _xerifaoInscriptionId;

  @override
  void initState() {
    super.initState();
    for (final player in widget.players) {
      _ratings[player.inscricaoId] = player.minhaNota;
    }
    final playerIds =
        widget.players.map((player) => player.inscricaoId).toSet();
    if (playerIds.contains(widget.initialBolaMurchaInscriptionId)) {
      _bolaMurchaInscriptionId = widget.initialBolaMurchaInscriptionId;
    }
    if (playerIds.contains(widget.initialXerifaoInscriptionId) &&
        widget.defenderInscriptionIds
            .contains(widget.initialXerifaoInscriptionId)) {
      _xerifaoInscriptionId = widget.initialXerifaoInscriptionId;
    }
  }

  void _save() {
    if (_ratings.values.any((rating) => rating == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Avalie todos os demais participantes.')),
      );
      return;
    }
    Navigator.of(context).pop([
      for (final player in widget.players)
        {
          'inscricao_id': player.inscricaoId,
          'nota': _ratings[player.inscricaoId],
          'bola_murcha': player.inscricaoId == _bolaMurchaInscriptionId,
          'xerifao': player.inscricaoId == _xerifaoInscriptionId,
        },
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final defenders = widget.players
        .where(
          (player) =>
              widget.defenderInscriptionIds.contains(player.inscricaoId),
        )
        .toList();
    final width = math.max(0.0, MediaQuery.sizeOf(context).width - 48);

    return AlertDialog(
      title: const Text('Avaliar jogadores'),
      content: SizedBox(
        width: math.min(420.0, width),
        child: ListView(
          shrinkWrap: true,
          children: [
            const Text('Dê uma nota de 1 a 10 para cada colega presente.'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _bolaMurchaInscriptionId ?? '',
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Bola Murcha (opcional)',
              ),
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('Sem voto'),
                ),
                for (final player in widget.players)
                  DropdownMenuItem(
                    value: player.inscricaoId,
                    child: Text(player.nome),
                  ),
              ],
              onChanged: (value) => setState(
                () => _bolaMurchaInscriptionId =
                    value == null || value.isEmpty ? null : value,
              ),
            ),
            const SizedBox(height: 8),
            if (defenders.isEmpty)
              const Text('Não há zagueiros elegíveis para Xerifão.')
            else
              DropdownButtonFormField<String>(
                initialValue: _xerifaoInscriptionId ?? '',
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Xerifão (zagueiros, opcional)',
                ),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Sem voto'),
                  ),
                  for (final player in defenders)
                    DropdownMenuItem(
                      value: player.inscricaoId,
                      child: Text(player.nome),
                    ),
                ],
                onChanged: (value) => setState(
                  () => _xerifaoInscriptionId =
                      value == null || value.isEmpty ? null : value,
                ),
              ),
            const SizedBox(height: 8),
            for (final player in widget.players)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(player.nome),
                subtitle: Text(
                  player.notaMedia == null
                      ? 'Ainda sem média'
                      : 'Média atual: ${player.notaMedia!.toStringAsFixed(1)}',
                ),
                trailing: SizedBox(
                  width: 104,
                  child: DropdownButtonFormField<int>(
                    initialValue: _ratings[player.inscricaoId],
                    hint: const Text('Nota'),
                    items: [
                      for (var rating = 1; rating <= 10; rating++)
                        DropdownMenuItem(
                          value: rating,
                          child: Text('$rating'),
                        ),
                    ],
                    onChanged: (rating) => setState(
                      () => _ratings[player.inscricaoId] = rating,
                    ),
                  ),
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
        FilledButton(
          onPressed: _save,
          child: const Text('Enviar avaliações'),
        ),
      ],
    );
  }
}
