import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/football_group.dart';
import '../models/group_payment.dart';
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

final groupPaymentsMembersProvider = FutureProvider.autoDispose
    .family<List<GroupPaymentMember>, ({String groupId, DateTime competence})>(
        (ref, query) {
  return ref.watch(groupsRepositoryProvider).fetchPaymentMembers(
        groupId: query.groupId,
        competence: query.competence,
      );
});

final overdueGroupPaymentsProvider =
    StreamProvider.autoDispose<List<OverdueGroupPayment>>((ref) {
  final repository = ref.watch(groupsRepositoryProvider);
  final controller = StreamController<List<OverdueGroupPayment>>();

  Future<void> refresh() async {
    try {
      final payments = await repository.fetchOverduePayments();
      if (!controller.isClosed) controller.add(payments);
    } catch (error, stackTrace) {
      if (!controller.isClosed) controller.addError(error, stackTrace);
    }
  }

  refresh();
  final timer = Timer.periodic(const Duration(hours: 1), (_) => refresh());
  ref.onDispose(() {
    timer.cancel();
    controller.close();
  });
  return controller.stream;
});
