import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/error_translator.dart';
import '../core/utils/formatters.dart';
import '../models/inscricao.dart';
import '../models/partida.dart';
import '../providers/auth_provider.dart';
import '../providers/partidas_provider.dart';
import '../widgets/status_badge.dart';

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

  Future<void> _toggleStatus(Partida partida) async {
    final novoStatus = partida.isAberta
        ? PartidaStatus.fechada
        : PartidaStatus.aberta;

    setState(() => _isMutating = true);
    try {
      await ref.read(partidasRepositoryProvider).atualizarStatusPartida(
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

  Future<void> _inscreverMensalista() async {
    setState(() => _isMutating = true);
    try {
      await ref
          .read(partidasRepositoryProvider)
          .inscreverMensalista(widget.partidaId);
      if (!mounted) return;
      showSuccessSnackBar(context, 'Inscrição realizada com sucesso!');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _openAdicionarConvidadoSheet() async {
    final nome = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => const _AdicionarConvidadoSheet(),
    );

    if (nome == null || nome.trim().isEmpty || !mounted) return;

    setState(() => _isMutating = true);
    try {
      await ref.read(partidasRepositoryProvider).inscreverConvidado(
            partidaId: widget.partidaId,
            nomeConvidado: nome.trim(),
          );
      if (!mounted) return;
      showSuccessSnackBar(
        context,
        'Convidado "${nome.trim()}" adicionado à lista!',
      );
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _confirmarRemocaoAdmin(Inscricao inscricao) async {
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final isAdmin = user?.isAdmin ?? false;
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
      body: partidaAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              translateSupabaseError(error),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (partida) {
          if (partida == null) {
            return const Center(
              child: Text('Partida não encontrada.'),
            );
          }

          return inscricoesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  translateSupabaseError(error),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            data: (inscricoes) {
              final confirmados =
                  inscricoes.where((i) => i.isConfirmado).toList();
              final espera = inscricoes.where((i) => i.isEspera).toList();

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
                        ),
                        const SizedBox(height: 20),
                        _SectionHeader(
                          title: 'Confirmados',
                          countLabel:
                              '${confirmados.length} / ${partida.limiteVagas}',
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 8),
                        if (confirmados.isEmpty)
                          const _EmptyListCard(
                            message: 'Nenhum jogador confirmado ainda.',
                          )
                        else
                          Card(
                            child: Column(
                              children: [
                                for (var i = 0; i < confirmados.length; i++) ...[
                                  if (i > 0) const Divider(height: 1),
                                  _ParticipanteTile(
                                    numero: i + 1,
                                    inscricao: confirmados[i],
                                    isCurrentUser: confirmados[i].usuarioId ==
                                        user?.id,
                                    isAdmin: isAdmin,
                                    isEspera: false,
                                    onDelete: _isMutating
                                        ? null
                                        : () => _confirmarRemocaoAdmin(
                                              confirmados[i],
                                            ),
                                  ),
                                ],
                              ],
                            ),
                          ),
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
                                        : () =>
                                            _confirmarRemocaoAdmin(espera[i]),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                  if (partida.isAberta)
                    _MensalistaActionsBar(
                      isMutating: _isMutating,
                      onEuVou: _inscreverMensalista,
                      onAdicionarConvidado: _openAdicionarConvidadoSheet,
                    ),
                ],
              );
            },
          );
        },
      ),
    );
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
  });

  final Partida partida;
  final int confirmadosCount;
  final int esperaCount;
  final bool isAdmin;
  final bool isMutating;
  final VoidCallback onToggleStatus;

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
    final badgeColor =
        isEspera ? const Color(0xFFB25E09) : theme.colorScheme.primary;

    return ListTile(
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: badgeColor.withValues(alpha: 0.14),
        child: Text(
          '$numero',
          style: TextStyle(
            color: badgeColor,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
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
}

class _MensalistaActionsBar extends StatelessWidget {
  const _MensalistaActionsBar({
    required this.isMutating,
    required this.onEuVou,
    required this.onAdicionarConvidado,
  });

  final bool isMutating;
  final VoidCallback onEuVou;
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
        child: Row(
          children: [
            Expanded(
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
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: isMutating ? null : onAdicionarConvidado,
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Convidado'),
              ),
            ),
          ],
        ),
      ),
    );
  }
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

  @override
  void dispose() {
    _nomeController.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(_nomeController.text.trim());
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
              'Informe o nome completo do convidado para incluí-lo na lista.',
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
