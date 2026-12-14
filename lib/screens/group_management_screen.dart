import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/error_translator.dart';
import '../models/football_group.dart';
import '../providers/groups_provider.dart';
import '../providers/partidas_provider.dart';
import '../widgets/responsive_content.dart';

class GroupManagementScreen extends ConsumerWidget {
  const GroupManagementScreen({super.key});

  Future<void> _createGroup(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Criar grupo'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'Nome do grupo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Criar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().length < 3) return;

    try {
      final groupId =
          await ref.read(groupsRepositoryProvider).createGroup(name.trim());
      ref.invalidate(userGroupsProvider);
      ref.read(selectedGroupIdProvider.notifier).state = groupId;
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(translateSupabaseError(error))),
        );
      }
    }
  }

  Future<void> _addMember(
    BuildContext context,
    WidgetRef ref,
    FootballGroup group,
  ) async {
    var queryText = '';
    List<MonthlyMemberSearchResult> results = [];
    Object? searchError;
    var searching = false;
    var dialogIsOpen = true;
    var searchGeneration = 0;
    Timer? searchDebounce;

    Future<void> search(
      String query,
      StateSetter setDialogState, {
      int? requestGeneration,
    }) async {
      final normalizedQuery = query.trim();
      final generation = requestGeneration ?? ++searchGeneration;
      if (!dialogIsOpen || generation != searchGeneration) return;
      searchDebounce?.cancel();
      if (normalizedQuery.length < 2) {
        setDialogState(() {
          results = [];
          searchError = null;
          searching = false;
        });
        return;
      }

      setDialogState(() {
        searching = true;
        searchError = null;
      });
      try {
        final found =
            await ref.read(groupsRepositoryProvider).searchMonthlyMembers(
                  groupId: group.id,
                  query: normalizedQuery,
                );
        if (!dialogIsOpen || generation != searchGeneration) return;
        setDialogState(() {
          results = found;
          searching = false;
        });
      } catch (error) {
        if (!dialogIsOpen || generation != searchGeneration) return;
        setDialogState(() {
          searchError = error;
          searching = false;
        });
      }
    }

    void scheduleSearch(String query, StateSetter setDialogState) {
      searchDebounce?.cancel();
      final generation = ++searchGeneration;
      if (query.trim().length < 2) {
        setDialogState(() {
          results = [];
          searchError = null;
          searching = false;
        });
        return;
      }

      setDialogState(() {
        results = [];
        searchError = null;
        searching = true;
      });
      searchDebounce = Timer(
        const Duration(milliseconds: 350),
        () => search(
          query,
          setDialogState,
          requestGeneration: generation,
        ),
      );
    }

    final selected = await showDialog<MonthlyMemberSearchResult>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Adicionar mensalista'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: (query) {
                    queryText = query;
                    scheduleSearch(query, setDialogState);
                  },
                  onSubmitted: (query) {
                    queryText = query;
                    search(query, setDialogState);
                  },
                  decoration: InputDecoration(
                    labelText: 'Nome, telefone ou e-mail',
                    suffixIcon: IconButton(
                      onPressed: searching
                          ? null
                          : () => search(queryText, setDialogState),
                      icon: const Icon(Icons.search),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (searching)
                  const LinearProgressIndicator()
                else if (searchError != null)
                  Text(translateSupabaseError(searchError!))
                else if (queryText.trim().isNotEmpty &&
                    queryText.trim().length < 2)
                  const Text('Digite ao menos dois caracteres para buscar.')
                else if (results.isEmpty)
                  const Text('Busque mensalistas ainda não adicionados.')
                else
                  SizedBox(
                    height: 240,
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: results.length,
                      itemBuilder: (context, index) {
                        final result = results[index];
                        return ListTile(
                          title: Text(result.name),
                          subtitle:
                              result.phone == null ? null : Text(result.phone!),
                          onTap: () {
                            dialogIsOpen = false;
                            searchDebounce?.cancel();
                            Navigator.pop(dialogContext, result);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                dialogIsOpen = false;
                searchDebounce?.cancel();
                Navigator.pop(dialogContext);
              },
              child: const Text('Fechar'),
            ),
          ],
        ),
      ),
    );
    dialogIsOpen = false;
    searchDebounce?.cancel();
    searchGeneration++;
    if (selected == null) return;

    try {
      await ref.read(groupsRepositoryProvider).addMonthlyMember(
            groupId: group.id,
            userId: selected.userId,
            isAdmin: false,
          );
      ref.invalidate(groupMembersProvider(group.id));
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(translateSupabaseError(error))),
        );
      }
    }
  }

  Future<void> _createInvite(
    BuildContext context,
    WidgetRef ref,
    FootballGroup group,
  ) async {
    try {
      final code =
          await ref.read(groupsRepositoryProvider).createInvite(group.id);
      if (!context.mounted) return;
      final link = Uri(
        scheme: 'rachamanager',
        host: 'app',
        path: '/join-group/$code',
      ).toString();
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Convite do grupo'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Código de uso único'),
              const SizedBox(height: 4),
              SelectableText(code),
              const SizedBox(height: 16),
              const Text('Link para abrir no aplicativo'),
              const SizedBox(height: 4),
              SelectableText(link),
              const SizedBox(height: 12),
              const Text(
                'Quem aceitar será adicionado como mensalista. '
                'Cada código só pode ser usado uma vez.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (!dialogContext.mounted || !context.mounted) return;
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Código copiado.')),
                );
              },
              child: const Text('Copiar código'),
            ),
            FilledButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: link));
                if (!dialogContext.mounted || !context.mounted) return;
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Link copiado.')),
                );
              },
              child: const Text('Copiar link'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(translateSupabaseError(error))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupsAsync = ref.watch(userGroupsProvider);
    final activeGroup = ref.watch(currentGroupProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Gerenciar grupos')),
      body: ResponsiveContent(
        child: groupsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Text(translateSupabaseError(error)),
          ),
          data: (groups) {
            if (groups.isEmpty) {
              return const Center(
                child: Text('Você ainda não faz parte de um grupo.'),
              );
            }
            final group = groups.firstWhere(
              (item) => item.id == activeGroup?.id,
              orElse: () => groups.first,
            );
            final membersAsync = ref.watch(groupMembersProvider(group.id));

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: DropdownButtonFormField<String>(
                    initialValue: group.id,
                    decoration: const InputDecoration(labelText: 'Grupo ativo'),
                    items: [
                      for (final item in groups)
                        DropdownMenuItem(
                          value: item.id,
                          child: Text(item.name),
                        ),
                    ],
                    onChanged: (id) {
                      if (id == null) return;
                      ref.read(selectedGroupIdProvider.notifier).state = id;
                      ref.invalidate(partidasStreamProvider);
                    },
                  ),
                ),
                if (group.isAdmin)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final actions = [
                              OutlinedButton.icon(
                                onPressed: () => _createGroup(context, ref),
                                icon: const Icon(
                                    Icons.create_new_folder_outlined),
                                label: const Text('Criar grupo'),
                              ),
                              FilledButton.icon(
                                onPressed: () =>
                                    _addMember(context, ref, group),
                                icon: const Icon(Icons.person_add_alt_1),
                                label: const Text('Adicionar mensalista'),
                              ),
                            ];
                            if (constraints.maxWidth < 520) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  actions[0],
                                  const SizedBox(height: 8),
                                  actions[1],
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: actions[0]),
                                const SizedBox(width: 8),
                                Expanded(child: actions[1]),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => _createInvite(context, ref, group),
                          icon: const Icon(Icons.link),
                          label: const Text('Gerar convite de uso único'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: membersAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, _) => Center(
                      child: Text(translateSupabaseError(error)),
                    ),
                    data: (members) => ListView.separated(
                      itemCount: members.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) => _MemberTile(
                        group: group,
                        member: members[index],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MemberTile extends ConsumerWidget {
  const _MemberTile({required this.group, required this.member});

  final FootballGroup group;
  final GroupMember member;

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remover ${member.name}?'),
        content: const Text('A pessoa deixará de acessar este grupo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(groupsRepositoryProvider).removeMember(
            groupId: group.id,
            userId: member.userId,
          );
      ref.invalidate(groupMembersProvider(group.id));
      ref.invalidate(userGroupsProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(translateSupabaseError(error))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!group.isAdmin) {
      return ListTile(
        title: Text(member.name),
        subtitle: Text(member.isAdmin ? 'Administrador' : 'Mensalista'),
      );
    }
    return ListTile(
      title: Text(member.name),
      subtitle: Text(member.isAdmin ? 'Administrador' : 'Mensalista'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch(
            value: member.isAdmin,
            onChanged: (value) async {
              try {
                await ref.read(groupsRepositoryProvider).setGroupAdmin(
                      groupId: group.id,
                      userId: member.userId,
                      isAdmin: value,
                    );
                ref.invalidate(groupMembersProvider(group.id));
                ref.invalidate(userGroupsProvider);
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(translateSupabaseError(error))),
                  );
                }
              }
            },
          ),
          PopupMenuButton<String>(
            tooltip: 'Ações do membro',
            onSelected: (value) {
              if (value == 'remove') _remove(context, ref);
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'remove',
                child: Text('Remover do grupo'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
