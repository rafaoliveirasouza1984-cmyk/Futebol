import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/error_translator.dart';
import '../core/utils/formatters.dart';
import '../models/app_user.dart';
import '../models/inscricao.dart';
import '../models/live_goal_event.dart';
import '../models/match_award.dart';
import '../models/partida.dart';
import '../models/player_statistics.dart';
import '../providers/auth_provider.dart';
import '../providers/groups_provider.dart';
import '../providers/partidas_provider.dart';
import '../services/team_draw_service.dart';
import '../widgets/match_statistics_dialogs.dart';
import '../widgets/responsive_content.dart';
import '../widgets/status_badge.dart';
import '../widgets/team_draw_dialog.dart';

class PartidaDetailScreen extends ConsumerStatefulWidget {
  const PartidaDetailScreen({
    super.key,
    required this.partidaId,
  });

  final String partidaId;

  @override
  ConsumerState<PartidaDetailScreen> createState() =>
      _PartidaDetailScreenState();
}

class _PartidaDetailScreenState extends ConsumerState<PartidaDetailScreen> {
  bool _isMutating = false;
  bool _isLoadingAbsences = true;
  Object? _absenceError;
  List<MatchAbsence> _absences = [];
  String? _absenceGroupId;

  @override
  void initState() {
    super.initState();
  }

  Future<void> _loadAbsences(String groupId) async {
    setState(() {
      _isLoadingAbsences = true;
      _absenceError = null;
    });
    try {
      final absences = await ref
          .read(partidasRepositoryProvider)
          .fetchAbsences(groupId, widget.partidaId);
      if (!mounted) return;
      setState(() {
        _absences = absences;
        _isLoadingAbsences = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _absenceError = error;
        _isLoadingAbsences = false;
      });
    }
  }

  Future<void> _toggleStatus(Partida partida) async {
    final novoStatus =
        partida.isAberta ? PartidaStatus.fechada : PartidaStatus.aberta;

    setState(() => _isMutating = true);
    try {
      await ref.read(partidasRepositoryProvider).atualizarStatusPartida(
            groupId: partida.grupoId,
            partidaId: partida.id,
            novoStatus: novoStatus,
          );
      if (!mounted) return;
      showSuccessSnackBar(
        context,
        novoStatus == PartidaStatus.fechada
            ? 'Lista travada! Novas inscrições bloqueadas.'
            : 'Lista reaberta para inscrições.',
      );
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _finalizarPartida(Partida partida) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Finalizar partida?'),
        content: const Text(
          'A lista será encerrada e os dados pós-jogo ficarão disponíveis.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Finalizar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isMutating = true);
    try {
      await ref.read(partidasRepositoryProvider).atualizarStatusPartida(
            groupId: partida.grupoId,
            partidaId: partida.id,
            novoStatus: PartidaStatus.finalizada,
          );
      if (mounted) {
        showSuccessSnackBar(context, 'Partida finalizada.');
      }
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _registrarEstatisticas(
    Partida partida,
    List<Inscricao> confirmados,
  ) async {
    setState(() => _isMutating = true);
    try {
      final repository = ref.read(partidasRepositoryProvider);
      final existing =
          await repository.fetchMatchStatistics(partida.grupoId, partida.id);
      if (!mounted) return;
      final statistics = await showMatchStatisticsDialog(
        context,
        players: confirmados,
        existingStatistics: existing,
        liveGoalsRecorded: existing.any((item) => item.temEventos),
      );
      if (statistics == null || !mounted) return;
      await repository.saveMatchStatistics(
        groupId: partida.grupoId,
        partidaId: partida.id,
        statistics: statistics,
      );
      if (mounted) {
        ref.invalidate(
          matchAwardsProvider((
            groupId: partida.grupoId,
            partidaId: partida.id,
          )),
        );
        showSuccessSnackBar(context, 'Estatísticas da partida salvas.');
      }
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _avaliarJogadores(Partida partida, String usuarioId) async {
    setState(() => _isMutating = true);
    try {
      final repository = ref.read(partidasRepositoryProvider);
      final statistics =
          await repository.fetchMatchStatistics(partida.grupoId, partida.id);
      if (!mounted) return;

      final currentPlayer = statistics.where(
        (player) => player.usuarioId == usuarioId,
      );
      if (currentPlayer.isEmpty ||
          !currentPlayer.first.estatisticasRegistradas) {
        showErrorSnackBar(
          context,
          Exception('O administrador ainda não registrou a participação.'),
        );
        return;
      }
      if (!currentPlayer.first.participou) {
        showErrorSnackBar(
          context,
          Exception('A avaliação fica disponível somente a quem participou.'),
        );
        return;
      }

      final players = statistics
          .where(
            (player) =>
                player.participou &&
                player.inscricaoId != currentPlayer.first.inscricaoId,
          )
          .toList();
      if (players.isEmpty) {
        showSuccessSnackBar(
            context, 'Não há outros participantes para avaliar.');
        return;
      }

      final votingOptions = await repository.fetchMatchVotingOptions(
        partida.grupoId,
        partida.id,
      );
      if (!mounted) return;
      final ratings = await showPlayerRatingsDialog(
        context,
        players: players,
        defenderInscriptionIds: votingOptions.defenderInscriptionIds,
        initialBolaMurchaInscriptionId: votingOptions.bolaMurchaInscriptionId,
        initialXerifaoInscriptionId: votingOptions.xerifaoInscriptionId,
      );
      if (ratings == null || !mounted) return;
      await repository.submitPlayerRatings(
        groupId: partida.grupoId,
        partidaId: partida.id,
        ratings: ratings,
      );
      if (mounted) {
        ref.invalidate(
          matchAwardsProvider((
            groupId: partida.grupoId,
            partidaId: partida.id,
          )),
        );
        showSuccessSnackBar(context, 'Avaliações pós-jogo enviadas.');
      }
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _informarAusencia({
    required String groupId,
    MatchAbsence? currentAbsence,
  }) async {
    final result = await showAbsenceReasonDialog(
      context,
      currentAbsence: currentAbsence,
    );
    if (result == null || !mounted) return;

    setState(() => _isMutating = true);
    try {
      await ref.read(partidasRepositoryProvider).definirPresencaMensalista(
            groupId: groupId,
            partidaId: widget.partidaId,
            vaiComparecer: false,
            motivo: result.motivo,
            detalhe: result.detalhe,
          );
      await _loadAbsences(groupId);
      if (mounted) {
        showSuccessSnackBar(
          context,
          'Ausência registrada e vaga liberada.',
        );
      }
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _retomarInscricao(String groupId) async {
    setState(() => _isMutating = true);
    try {
      await ref.read(partidasRepositoryProvider).definirPresencaMensalista(
            groupId: groupId,
            partidaId: widget.partidaId,
            vaiComparecer: true,
          );
      await _loadAbsences(groupId);
      if (mounted) {
        showSuccessSnackBar(
          context,
          'Inscrição retomada; sua posição depende das vagas disponíveis.',
        );
      }
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _inscreverMensalista(String groupId) async {
    setState(() => _isMutating = true);
    try {
      await ref
          .read(partidasRepositoryProvider)
          .inscreverMensalista(groupId: groupId, partidaId: widget.partidaId);
      if (!mounted) return;
      showSuccessSnackBar(context, 'Inscrição realizada com sucesso!');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _openAdicionarConvidadoSheet(String groupId) async {
    final convidado = await showModalBottomSheet<_ConvidadoCadastro>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => const _AdicionarConvidadoSheet(),
    );

    if (convidado == null || !mounted) return;

    setState(() => _isMutating = true);
    try {
      await ref.read(partidasRepositoryProvider).inscreverConvidado(
            groupId: groupId,
            partidaId: widget.partidaId,
            nomeConvidado: convidado.nome,
            posicao: convidado.posicao,
          );
      if (!mounted) return;
      showSuccessSnackBar(
        context,
        'Convidado "${convidado.nome}" adicionado à lista!',
      );
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _sortearTimes(
    String groupId,
    List<Inscricao> confirmados,
  ) async {
    setState(() => _isMutating = true);
    try {
      final userIds = confirmados
          .where((inscricao) => !inscricao.isConvidado)
          .map((inscricao) => inscricao.usuarioId)
          .whereType<String>()
          .toList();
      final positions = await ref
          .read(partidasRepositoryProvider)
          .fetchPlayerPositions(groupId, userIds);

      if (!mounted) return;
      final players = confirmados.map((inscricao) {
        final position = inscricao.isConvidado
            ? inscricao.posicao
            : positions[inscricao.usuarioId] ?? inscricao.posicao;
        return TeamDrawPlayer(
          id: inscricao.id,
          name: inscricao.nomeParticipante,
          position: position,
          skillLevel: 3,
        );
      }).toList();

      final teams = await showTeamDrawSetupDialog(context, players);
      if (teams == null || !mounted) return;
      await showDrawnTeamsDialog(context, teams);
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _confirmarRemocaoAdmin(
    String groupId,
    Inscricao inscricao,
  ) async {
    final promover = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remover ${inscricao.nomeParticipante}?'),
        content: const Text(
          'Deseja promover automaticamente o primeiro da fila de espera?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancelar'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Apenas Remover'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remover e Promover'),
          ),
        ],
      ),
    );

    if (promover == null || !mounted) return;

    setState(() => _isMutating = true);
    try {
      await ref.read(partidasRepositoryProvider).adminRemoverParticipante(
            groupId: groupId,
            partidaId: widget.partidaId,
            inscricaoId: inscricao.id,
            promoverProximo: promover,
          );
      if (!mounted) return;
      showSuccessSnackBar(
        context,
        promover
            ? '${inscricao.nomeParticipante} removido e fila atualizada.'
            : '${inscricao.nomeParticipante} removido da partida.',
      );
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _addLiveGoal(
    String groupId,
    List<Inscricao> players,
  ) async {
    if (players.isEmpty) return;
    String scorerId = players.first.id;
    String? assisterId;
    final result = await showDialog<Map<String, String?>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Registrar gol'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: scorerId,
                decoration: const InputDecoration(labelText: 'Autor do gol'),
                items: [
                  for (final player in players)
                    DropdownMenuItem(
                      value: player.id,
                      child: Text(player.nomeParticipante),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setDialogState(() {
                    scorerId = value;
                    if (assisterId == value) assisterId = null;
                  });
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: assisterId,
                decoration: const InputDecoration(
                  labelText: 'Assistência (opcional)',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Sem assistência'),
                  ),
                  for (final player in players.where((p) => p.id != scorerId))
                    DropdownMenuItem<String?>(
                      value: player.id,
                      child: Text(player.nomeParticipante),
                    ),
                ],
                onChanged: (value) => setDialogState(() => assisterId = value),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, {
                'autor': scorerId,
                'assistente': assisterId,
              }),
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;

    setState(() => _isMutating = true);
    try {
      await ref.read(partidasRepositoryProvider).registerLiveGoal(
            groupId: groupId,
            partidaId: widget.partidaId,
            scorerInscriptionId: result['autor']!,
            assisterInscriptionId: result['assistente'],
          );
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _removeLiveGoal(String groupId, LiveGoalEvent event) async {
    setState(() => _isMutating = true);
    try {
      await ref.read(partidasRepositoryProvider).removeLiveGoal(
            groupId: groupId,
            partidaId: widget.partidaId,
            goalId: event.id,
          );
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final groups = ref.watch(userGroupsProvider).valueOrNull ?? const [];
    final partidaAsync = ref.watch(partidaStreamProvider(widget.partidaId));
    final inscricoesAsync =
        ref.watch(inscricoesStreamProvider(widget.partidaId));

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Detalhes da Partida',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ResponsiveContent(
        child: partidaAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    translateSupabaseError(error),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () =>
                        ref.invalidate(partidaStreamProvider(widget.partidaId)),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
          ),
          data: (partida) {
            if (partida == null) {
              return const Center(
                child: Text('Partida não encontrada.'),
              );
            }

            if (_absenceGroupId != partida.grupoId) {
              _absenceGroupId = partida.grupoId;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _loadAbsences(partida.grupoId);
              });
            }
            var isAdmin = false;
            for (final group in groups) {
              if (group.id == partida.grupoId) {
                isAdmin = group.isAdmin;
                break;
              }
            }
            return inscricoesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        translateSupabaseError(error),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => ref.invalidate(
                          inscricoesStreamProvider(widget.partidaId),
                        ),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Tentar novamente'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (inscricoes) {
                final confirmados =
                    inscricoes.where((i) => i.isConfirmado).toList();
                final espera = inscricoes.where((i) => i.isEspera).toList();
                final goalsAsync =
                    ref.watch(liveGoalEventsStreamProvider(partida.id));
                Inscricao? inscricaoAtual;
                for (final inscricao in inscricoes) {
                  if (inscricao.usuarioId == user?.id) {
                    inscricaoAtual = inscricao;
                    break;
                  }
                }
                MatchAbsence? ausenciaAtual;
                for (final ausencia in _absences) {
                  if (ausencia.usuarioId == user?.id) {
                    ausenciaAtual = ausencia;
                    break;
                  }
                }

                return Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          _PartidaHeaderCard(
                            partida: partida,
                            confirmadosCount: confirmados.length,
                            esperaCount: espera.length,
                            isAdmin: isAdmin,
                            isMutating: _isMutating,
                            onToggleStatus: () => _toggleStatus(partida),
                            onFinalize: () => _finalizarPartida(partida),
                          ),
                          if (_absenceError != null)
                            Card(
                              child: ListTile(
                                leading: const Icon(Icons.error_outline),
                                title: Text(
                                  translateSupabaseError(_absenceError!),
                                ),
                                trailing: IconButton(
                                  tooltip: 'Tentar novamente',
                                  onPressed: _isLoadingAbsences
                                      ? null
                                      : () => _loadAbsences(partida.grupoId),
                                  icon: const Icon(Icons.refresh),
                                ),
                              ),
                            ),
                          if (_isLoadingAbsences &&
                              inscricaoAtual?.isRecusado == true)
                            const LinearProgressIndicator(),
                          if (_absences.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Card(
                              child: Column(
                                children: [
                                  for (var index = 0;
                                      index < _absences.length;
                                      index++) ...[
                                    if (index > 0) const Divider(height: 1),
                                    ListTile(
                                      leading: const Icon(
                                        Icons.event_busy_outlined,
                                      ),
                                      title: Text(
                                        isAdmin
                                            ? _absences[index].nome
                                            : 'Sua ausência está registrada',
                                      ),
                                      subtitle: Text(
                                        _absences[index].motivoLabel,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          _SectionHeader(
                            title: 'Confirmados',
                            countLabel:
                                '${confirmados.length} / ${partida.limiteVagas}',
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          if (isAdmin && confirmados.length >= 2) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _isMutating || confirmados.length < 2
                                    ? null
                                    : () => _sortearTimes(
                                        partida.grupoId, confirmados),
                                icon: const Icon(Icons.shuffle),
                                label: const Text('Sortear times'),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          if (confirmados.isEmpty)
                            const _EmptyListCard(
                              message: 'Nenhum jogador confirmado ainda.',
                            )
                          else
                            Card(
                              child: Column(
                                children: [
                                  for (var i = 0;
                                      i < confirmados.length;
                                      i++) ...[
                                    if (i > 0) const Divider(height: 1),
                                    _ParticipanteTile(
                                      numero: i + 1,
                                      inscricao: confirmados[i],
                                      isCurrentUser:
                                          confirmados[i].usuarioId == user?.id,
                                      isAdmin: isAdmin,
                                      isEspera: false,
                                      onDelete: _isMutating
                                          ? null
                                          : () => _confirmarRemocaoAdmin(
                                                partida.grupoId,
                                                confirmados[i],
                                              ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          if (goalsAsync.hasValue &&
                                  goalsAsync.value!.isNotEmpty ||
                              (isAdmin && !partida.isFinalizada)) ...[
                            const SizedBox(height: 12),
                            _LiveGoalsCard(
                              events: goalsAsync.valueOrNull ?? const [],
                              players: confirmados,
                              isAdmin: isAdmin && !partida.isFinalizada,
                              isLoading: _isMutating,
                              onAdd: () =>
                                  _addLiveGoal(partida.grupoId, confirmados),
                              onRemove: (event) =>
                                  _removeLiveGoal(partida.grupoId, event),
                              streamError:
                                  goalsAsync.hasError ? goalsAsync.error : null,
                            ),
                          ],
                          if (isAdmin && partida.isFinalizada) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _isMutating
                                    ? null
                                    : () => _registrarEstatisticas(
                                          partida,
                                          confirmados,
                                        ),
                                icon: const Icon(Icons.edit_note),
                                label: const Text('Registrar estatísticas'),
                              ),
                            ),
                          ],
                          if (partida.isFinalizada &&
                              inscricaoAtual?.isConfirmado == true) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _isMutating || user == null
                                    ? null
                                    : () => _avaliarJogadores(
                                          partida,
                                          user.id,
                                        ),
                                icon: const Icon(Icons.star_outline),
                                label: const Text('Avaliar jogadores'),
                              ),
                            ),
                          ],
                          if (partida.isFinalizada) ...[
                            const SizedBox(height: 12),
                            _MatchAwardsCard(
                              groupId: partida.grupoId,
                              partidaId: partida.id,
                            ),
                          ],
                          const SizedBox(height: 20),
                          _SectionHeader(
                            title: 'Fila de Espera',
                            countLabel: '${espera.length}',
                            color: const Color(0xFFB25E09),
                          ),
                          const SizedBox(height: 8),
                          if (espera.isEmpty)
                            const _EmptyListCard(
                              message: 'Fila de espera vazia.',
                            )
                          else
                            Card(
                              child: Column(
                                children: [
                                  for (var i = 0; i < espera.length; i++) ...[
                                    if (i > 0) const Divider(height: 1),
                                    _ParticipanteTile(
                                      numero: i + 1,
                                      inscricao: espera[i],
                                      isCurrentUser:
                                          espera[i].usuarioId == user?.id,
                                      isAdmin: isAdmin,
                                      isEspera: true,
                                      onDelete: _isMutating
                                          ? null
                                          : () => _confirmarRemocaoAdmin(
                                                partida.grupoId,
                                                espera[i],
                                              ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                    if (!partida.isFinalizada &&
                        (partida.isAberta ||
                            ausenciaAtual != null ||
                            inscricaoAtual?.isConfirmado == true ||
                            inscricaoAtual?.isEspera == true))
                      _MensalistaActionsBar(
                        isMutating: _isMutating,
                        showEuVou: partida.isAberta &&
                            (inscricaoAtual == null ||
                                (inscricaoAtual.isRecusado &&
                                    ausenciaAtual == null)),
                        showAbsence:
                            !partida.dataHora.isBefore(DateTime.now()) &&
                                inscricaoAtual != null &&
                                (inscricaoAtual.isConfirmado ||
                                    inscricaoAtual.isEspera ||
                                    ausenciaAtual != null),
                        showResume: ausenciaAtual != null,
                        showConvidado:
                            partida.isAberta && ausenciaAtual == null,
                        onEuVou: () => _inscreverMensalista(partida.grupoId),
                        onAbsence: () => _informarAusencia(
                          groupId: partida.grupoId,
                          currentAbsence: ausenciaAtual,
                        ),
                        onResume: () => _retomarInscricao(partida.grupoId),
                        onAdicionarConvidado: () =>
                            _openAdicionarConvidadoSheet(partida.grupoId),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _MatchAwardsCard extends ConsumerWidget {
  const _MatchAwardsCard({
    required this.groupId,
    required this.partidaId,
  });

  final String groupId;
  final String partidaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final awards = ref.watch(
      matchAwardsProvider((groupId: groupId, partidaId: partidaId)),
    );
    return awards.when(
      loading: () => const SizedBox.shrink(),
      error: (error, _) => Card(
        child: ListTile(
          leading: const Icon(Icons.error_outline),
          title: Text(translateSupabaseError(error)),
          trailing: IconButton(
            tooltip: 'Tentar novamente',
            onPressed: () => ref.invalidate(
              matchAwardsProvider((groupId: groupId, partidaId: partidaId)),
            ),
            icon: const Icon(Icons.refresh),
          ),
        ),
      ),
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        return Card(
          child: Column(
            children: [
              const ListTile(
                leading: Icon(Icons.emoji_events_outlined),
                title: Text(
                  'Destaques da partida',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              for (final award in items)
                ListTile(
                  dense: true,
                  leading: Icon(_awardIcon(award.category)),
                  title: Text('${_awardName(award.category)}: '
                      '${award.playerName}'),
                  trailing: Text(
                    _awardValue(award),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  static String _awardName(String category) {
    switch (category) {
      case 'craque':
        return 'Craque';
      case 'pereba':
        return 'Pereba';
      case 'artilheiro':
        return 'Artilheiro';
      case 'garcom':
        return 'Garçom';
      case 'bola_murcha':
        return 'Bola Murcha';
      case 'xerifao':
        return 'Xerifão';
      default:
        return 'Destaque';
    }
  }

  static IconData _awardIcon(String category) {
    switch (category) {
      case 'craque':
        return Icons.emoji_events_outlined;
      case 'pereba':
        return Icons.sentiment_dissatisfied_outlined;
      case 'artilheiro':
        return Icons.sports_soccer;
      case 'garcom':
        return Icons.assistant_outlined;
      case 'bola_murcha':
        return Icons.thumb_down_alt_outlined;
      case 'xerifao':
        return Icons.shield_outlined;
      default:
        return Icons.star_outline;
    }
  }

  static String _awardValue(MatchAward award) {
    switch (award.category) {
      case 'craque':
      case 'pereba':
        return 'Média ${award.value.toStringAsFixed(1)}';
      case 'artilheiro':
        return '${award.value.toInt()} gols';
      case 'garcom':
        return '${award.value.toInt()} assistências';
      case 'bola_murcha':
      case 'xerifao':
        return '${award.value.toInt()} votos';
      default:
        return award.value.toString();
    }
  }
}

class _PartidaHeaderCard extends StatelessWidget {
  const _PartidaHeaderCard({
    required this.partida,
    required this.confirmadosCount,
    required this.esperaCount,
    required this.isAdmin,
    required this.isMutating,
    required this.onToggleStatus,
    required this.onFinalize,
  });

  final Partida partida;
  final int confirmadosCount;
  final int esperaCount;
  final bool isAdmin;
  final bool isMutating;
  final VoidCallback onToggleStatus;
  final VoidCallback onFinalize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = partida.limiteVagas > 0
        ? (confirmadosCount / partida.limiteVagas).clamp(0.0, 1.0)
        : 0.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    partida.local,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PartidaStatusBadge(status: partida.status),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: Colors.grey.shade700,
                ),
                const SizedBox(width: 6),
                Text(
                  AppFormatters.formatDataHora(partida.dataHora),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.payments_outlined,
                  size: 16,
                  color: Colors.grey.shade700,
                ),
                const SizedBox(width: 6),
                Text(
                  'Valor avulso: ${AppFormatters.formatValor(partida.valorAvulso)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$confirmadosCount / ${partida.limiteVagas} Confirmados',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                if (esperaCount > 0)
                  Text(
                    '$esperaCount na espera',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: const Color(0xFFB25E09),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: Colors.grey.shade200,
              ),
            ),
            if (isAdmin && !partida.isFinalizada) ...[
              const Divider(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Trava de Lista (Admin)',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          partida.isAberta
                              ? 'Lista aberta para inscrições'
                              : 'Lista fechada para novas inscrições',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: isMutating ? null : onFinalize,
                            icon: const Icon(Icons.flag_outlined),
                            label: const Text('Finalizar partida'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: partida.isAberta,
                    onChanged: isMutating ? null : (_) => onToggleStatus(),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LiveGoalsCard extends StatelessWidget {
  const _LiveGoalsCard({
    required this.events,
    required this.players,
    required this.isAdmin,
    required this.isLoading,
    required this.onAdd,
    required this.onRemove,
    this.streamError,
  });

  final List<LiveGoalEvent> events;
  final List<Inscricao> players;
  final bool isAdmin;
  final bool isLoading;
  final VoidCallback onAdd;
  final ValueChanged<LiveGoalEvent> onRemove;
  final Object? streamError;

  String _playerName(String inscriptionId) {
    for (final player in players) {
      if (player.id == inscriptionId) return player.nomeParticipante;
    }
    return 'Jogador removido';
  }

  @override
  Widget build(BuildContext context) {
    final assists =
        events.where((event) => event.assistenteInscricaoId != null).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.sports_soccer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Placar ao vivo: ${events.length} gols • $assists assistências',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (isAdmin)
                  IconButton(
                    tooltip: 'Registrar gol',
                    onPressed: isLoading ? null : onAdd,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
              ],
            ),
            if (streamError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  translateSupabaseError(streamError!),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            for (final event in events)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.sports_soccer, size: 20),
                title: Text(_playerName(event.autorInscricaoId)),
                subtitle: Text(
                  event.assistenteInscricaoId == null
                      ? 'Gol sem assistência'
                      : 'Assistência: ${_playerName(event.assistenteInscricaoId!)}',
                ),
                trailing: isAdmin
                    ? IconButton(
                        tooltip: 'Remover gol',
                        onPressed: isLoading ? null : () => onRemove(event),
                        icon: const Icon(Icons.delete_outline),
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.countLabel,
    required this.color,
  });

  final String title;
  final String countLabel;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            countLabel,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyListCard extends StatelessWidget {
  const _EmptyListCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Text(
            message,
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ),
      ),
    );
  }
}

class _ParticipanteTile extends StatelessWidget {
  const _ParticipanteTile({
    required this.numero,
    required this.inscricao,
    required this.isCurrentUser,
    required this.isAdmin,
    required this.isEspera,
    required this.onDelete,
  });

  final int numero;
  final Inscricao inscricao;
  final bool isCurrentUser;
  final bool isAdmin;
  final bool isEspera;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListTile(
      leading: SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: _buildAvatar(context)),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.surface,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  '$numero',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSecondary,
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              inscricao.nomeParticipante,
              style: const TextStyle(fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isCurrentUser) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Você',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ],
      ),
      subtitle: Text(
        inscricao.tipo.label,
        style: TextStyle(
          fontSize: 12,
          color: inscricao.isConvidado
              ? Colors.deepPurple.shade600
              : Colors.grey.shade600,
          fontWeight:
              inscricao.isConvidado ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      trailing: isAdmin
          ? IconButton(
              tooltip: 'Remover participante',
              onPressed: onDelete,
              icon: Icon(
                Icons.delete_outline,
                color: theme.colorScheme.error,
              ),
            )
          : null,
    );
  }

  Widget _buildAvatar(BuildContext context) {
    final theme = Theme.of(context);
    final photoUrl = inscricao.fotoUrl;
    final fallback = CircleAvatar(
      backgroundColor: isEspera
          ? const Color(0xFFB25E09).withValues(alpha: 0.12)
          : theme.colorScheme.primary.withValues(alpha: 0.12),
      child: Icon(
        inscricao.isConvidado ? Icons.person_add_alt_1 : Icons.person_outline,
        color: isEspera ? const Color(0xFFB25E09) : theme.colorScheme.primary,
      ),
    );

    if (photoUrl == null || photoUrl.isEmpty) return fallback;

    return ClipOval(
      child: Image.network(
        photoUrl,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'participant avatar',
              context: ErrorDescription(
                'while loading the profile photo for ${inscricao.nomeParticipante}',
              ),
            ),
          );
          return fallback;
        },
      ),
    );
  }
}

class _MensalistaActionsBar extends StatelessWidget {
  const _MensalistaActionsBar({
    required this.isMutating,
    required this.showEuVou,
    required this.showAbsence,
    required this.showResume,
    required this.showConvidado,
    required this.onEuVou,
    required this.onAbsence,
    required this.onResume,
    required this.onAdicionarConvidado,
  });

  final bool isMutating;
  final bool showEuVou;
  final bool showAbsence;
  final bool showResume;
  final bool showConvidado;
  final VoidCallback onEuVou;
  final VoidCallback onAbsence;
  final VoidCallback onResume;
  final VoidCallback onAdicionarConvidado;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            if (showEuVou)
              SizedBox(
                width: showConvidado ? null : double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isMutating ? null : onEuVou,
                  icon: isMutating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: const Text('Eu Vou'),
                ),
              ),
            if (showAbsence)
              OutlinedButton.icon(
                onPressed: isMutating ? null : onAbsence,
                icon: const Icon(Icons.event_busy_outlined),
                label: const Text('Não vou'),
              ),
            if (showResume)
              FilledButton.tonalIcon(
                onPressed: isMutating ? null : onResume,
                icon: const Icon(Icons.undo),
                label: const Text('Voltar para lista'),
              ),
            if (showConvidado)
              OutlinedButton.icon(
                onPressed: isMutating ? null : onAdicionarConvidado,
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Convidado'),
              ),
          ],
        ),
      ),
    );
  }
}

class _ConvidadoCadastro {
  const _ConvidadoCadastro({
    required this.nome,
    required this.posicao,
  });

  final String nome;
  final FootballPosition posicao;
}

class _AdicionarConvidadoSheet extends StatefulWidget {
  const _AdicionarConvidadoSheet();

  @override
  State<_AdicionarConvidadoSheet> createState() =>
      _AdicionarConvidadoSheetState();
}

class _AdicionarConvidadoSheetState extends State<_AdicionarConvidadoSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();
  FootballPosition? _selectedPosition;

  @override
  void dispose() {
    _nomeController.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final position = _selectedPosition;
    if (position == null) return;
    Navigator.of(context).pop(
      _ConvidadoCadastro(
        nome: _nomeController.text.trim(),
        posicao: position,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 24),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              'Adicionar Convidado',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Informe o nome e a posição do convidado.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nomeController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _confirm(),
              decoration: const InputDecoration(
                labelText: 'Nome do convidado',
                hintText: 'Ex: Lucas Silva',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (value) {
                if (value == null || value.trim().length < 2) {
                  return 'Informe o nome do convidado.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<FootballPosition>(
              initialValue: _selectedPosition,
              decoration: const InputDecoration(
                labelText: 'Posição em campo',
                prefixIcon: Icon(Icons.sports_soccer),
              ),
              items: FootballPosition.values
                  .map(
                    (position) => DropdownMenuItem(
                      value: position,
                      child: Text(position.label),
                    ),
                  )
                  .toList(),
              onChanged: (position) {
                setState(() => _selectedPosition = position);
              },
              validator: (position) =>
                  position == null ? 'Selecione a posição.' : null,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _confirm,
              child: const Text('Confirmar Convidado'),
            ),
          ],
        ),
      ),
    );
  }
}
