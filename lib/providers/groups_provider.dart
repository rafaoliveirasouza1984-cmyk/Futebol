import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/football_group.dart';
import '../repositories/groups_repository.dart';
import 'supabase_provider.dart';

final groupsRepositoryProvider = Provider<GroupsRepository>((ref) {
  return GroupsRepository(ref.watch(supabaseClientProvider));
});

final userGroupsProvider =
    FutureProvider.autoDispose<List<FootballGroup>>((ref) {
  return ref.watch(groupsRepositoryProvider).fetchMyGroups();
});

final selectedGroupIdProvider = StateProvider<String?>((ref) => null);

final currentGroupProvider = Provider<FootballGroup?>((ref) {
  final groups = ref.watch(userGroupsProvider).valueOrNull;
  if (groups == null || groups.isEmpty) return null;

  final selectedId = ref.watch(selectedGroupIdProvider);
  for (final group in groups) {
    if (group.id == selectedId) return group;
  }
  return groups.first;
});

final groupMembersProvider =
    FutureProvider.autoDispose.family<List<GroupMember>, String>(
  (ref, groupId) {
    return ref.watch(groupsRepositoryProvider).fetchMembers(groupId);
  },
);
