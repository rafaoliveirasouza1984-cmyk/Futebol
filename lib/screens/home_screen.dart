import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/errors/error_translator.dart';
import '../core/router/app_router.dart';
import '../core/utils/formatters.dart';
import '../models/partida.dart';
import '../providers/auth_provider.dart';
import '../providers/groups_provider.dart';
import '../providers/partidas_provider.dart';
import '../widgets/create_partida_sheet.dart';
import '../widgets/responsive_content.dart';
import '../widgets/status_badge.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(authControllerProvider.notifier).signOut();
    } catch (error) {
      if (context.mounted) showErrorSnackBar(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final group = ref.watch(currentGroupProvider);
    final groups = ref.watch(userGroupsProvider).valueOrNull ?? const [];
    final partidasAsync = ref.watch(filteredPartidasProvider);
    final showFinalizadas = ref.watch(showFinalizadasProvider);
    final isAdmin = group?.isAdmin ?? false;
    final isCompact = MediaQuery.sizeOf(context).width < 600;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Próximas Partidas',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            if (user != null)
              Text(
                '${user.nome} • ${isAdmin ? 'Administrador' : 'Mensalista'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Selecionar grupo',
            icon: const Icon(Icons.groups_outlined),
            onSelected: (value) {
              if (value == '__manage__') {
                context.push(AppRoutes.groups);
              } else if (value == '__join__') {
                context.push(AppRoutes.joinGroup);
              } else if (value == '__payments__') {
                context.push(AppRoutes.payments);
              } else if (value == '__refresh__') {
                ref.invalidate(userGroupsProvider);
              } else {
                ref.read(selectedGroupIdProvider.notifier).state = value;
                ref.invalidate(partidasStreamProvider);
              }
            },
            itemBuilder: (context) => [
              for (final item in groups)
                PopupMenuItem(
                  value: item.id,
                  child: Row(
                    children: [
                      if (item.id == group?.id)
                        const Icon(Icons.check, size: 18)
                      else
                        const SizedBox(width: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(item.name)),
                    ],
                  ),
                ),
              if (groups.isNotEmpty) const PopupMenuDivider(),
              if (groups.isNotEmpty)
                const PopupMenuItem(
                  value: '__manage__',
                  child: Text('Gerenciar grupos'),
                ),
              if (isAdmin)
                const PopupMenuItem(
                  value: '__payments__',
                  child: Text('Financeiro'),
                ),
              const PopupMenuItem(
                value: '__join__',
                child: Text('Entrar com convite'),
              ),
              const PopupMenuItem(
                value: '__refresh__',
                child: Text('Atualizar grupos'),
              ),
            ],
          ),
          if (isCompact)
            PopupMenuButton<String>(
              tooltip: 'Mais opções',
              icon: const Icon(Icons.more_vert),
              onSelected: (value) {
                if (value == '__profile__') {
                  context.push(AppRoutes.profile);
                } else if (value == '__statistics__') {
                  context.push(AppRoutes.statistics);
                } else if (value == '__history__') {
                  ref.read(showFinalizadasProvider.notifier).state =
                      !showFinalizadas;
                } else if (value == '__logout__') {
                  _signOut(context, ref);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: '__profile__',
                  child: Text('Meu perfil'),
                ),
                const PopupMenuItem(
                  value: '__statistics__',
                  child: Text('Estatísticas e rankings'),
                ),
                PopupMenuItem(
                  value: '__history__',
                  child: Text(
                    showFinalizadas
                        ? 'Ocultar finalizadas'
                        : 'Mostrar finalizadas',
                  ),
                ),
                const PopupMenuItem(
                  value: '__logout__',
                  child: Text('Sair'),
                ),
              ],
            )
          else ...[
            IconButton(
              tooltip: 'Meu perfil',
              onPressed: () => context.push(AppRoutes.profile),
              icon: user?.fotoUrl != null && user!.fotoUrl!.isNotEmpty
                  ? CircleAvatar(
                      radius: 15,
                      backgroundImage: NetworkImage(user.fotoUrl!),
                    )
                  : const Icon(Icons.account_circle_outlined),
            ),
            IconButton(
              tooltip: 'Estatísticas e rankings',
              onPressed: () => context.push(AppRoutes.statistics),
              icon: const Icon(Icons.emoji_events_outlined),
            ),
            IconButton(
              tooltip: showFinalizadas
                  ? 'Ocultar finalizadas'
                  : 'Mostrar finalizadas',
              onPressed: () {
                ref.read(showFinalizadasProvider.notifier).state =
                    !showFinalizadas;
              },
              icon: Icon(
                showFinalizadas ? Icons.history_toggle_off : Icons.history,
              ),
            ),
            IconButton(
              tooltip: 'Sair',
              onPressed: () => _signOut(context, ref),
              icon: const Icon(Icons.logout),
            ),
          ],
        ],
      ),
      body: ResponsiveContent(
        child: group == null
            ? ref.watch(userGroupsProvider).when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => Center(
                    child: Text(translateSupabaseError(error)),
                  ),
                  data: (_) => const Center(
                    child: Text(
                      'Você ainda não faz parte de um grupo. Peça a um administrador para adicioná-lo.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
            : Column(
                children: [
                  const _OverduePaymentsBanner(),
                  Expanded(
                    child: partidasAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, _) => Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.error_outline,
                                  size: 48, color: Colors.red),
                              const SizedBox(height: 12),
                              Text(
                                translateSupabaseError(error),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: () =>
                                    ref.invalidate(partidasStreamProvider),
                                icon: const Icon(Icons.refresh),
                                label: const Text('Tentar novamente'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      data: (partidas) {
                        if (partidas.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.sports_soccer_outlined,
                                    size: 64,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Nenhuma partida agendada',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    isAdmin
                                        ? 'Toque no botão + abaixo para criar uma nova partida.'
                                        : 'Aguarde o administrador publicar a próxima partida.',
                                    textAlign: TextAlign.center,
                                    style:
                                        TextStyle(color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        return LayoutBuilder(
                          builder: (context, constraints) {
                            Widget buildCard(int index) {
                              final partida = partidas[index];
                              return _PartidaCard(
                                partida: partida,
                                onTap: () => context
                                    .push(AppRoutes.partidaPath(partida.id)),
                              );
                            }

                            if (constraints.maxWidth >= 720) {
                              return GridView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 16, 16, 96),
                                itemCount: partidas.length,
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 560,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  mainAxisExtent: 196,
                                ),
                                itemBuilder: (context, index) =>
                                    buildCard(index),
                              );
                            }

                            return ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 16, 16, 96),
                              itemCount: partidas.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) => buildCard(index),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => showCreatePartidaSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('Nova Partida'),
            )
          : null,
    );
  }
}

class _OverduePaymentsBanner extends ConsumerWidget {
  const _OverduePaymentsBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payments = ref.watch(overdueGroupPaymentsProvider);
    return payments.when(
      loading: () => const SizedBox.shrink(),
      error: (error, _) => MaterialBanner(
        content: Text(
          'Não foi possível verificar mensalidades pendentes: '
          '${translateSupabaseError(error)}',
        ),
        leading: const Icon(Icons.error_outline),
        actions: [
          TextButton(
            onPressed: () => ref.invalidate(overdueGroupPaymentsProvider),
            child: const Text('Tentar novamente'),
          ),
        ],
      ),
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        final colors = Theme.of(context).colorScheme;
        return Card(
          color: colors.errorContainer,
          margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.notifications_active_outlined,
                        color: colors.onErrorContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Mensalidade pendente',
                        style: TextStyle(
                          color: colors.onErrorContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${item.groupName}: ${AppFormatters.formatValor(item.amount)}'
                      ' — vencimento ${AppFormatters.formatData(item.dueDate)}',
                      style: TextStyle(color: colors.onErrorContainer),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PartidaCard extends StatelessWidget {
  const _PartidaCard({
    required this.partida,
    required this.onTap,
  });

  final Partida partida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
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
                      style: theme.textTheme.titleMedium?.copyWith(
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
                  Expanded(
                    child: Text(
                      AppFormatters.formatDataHora(partida.dataHora),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.payments_outlined,
                    size: 16,
                    color: Colors.grey.shade700,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Avulso: ${AppFormatters.formatValor(partida.valorAvulso)}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.groups_outlined,
                    size: 16,
                    color: Colors.grey.shade700,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${partida.limiteVagas} vagas',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right,
                    color: Colors.grey.shade500,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
