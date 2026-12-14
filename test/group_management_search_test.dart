import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futebol_racha/models/football_group.dart';
import 'package:futebol_racha/providers/groups_provider.dart';
import 'package:futebol_racha/repositories/groups_repository.dart';
import 'package:futebol_racha/screens/group_management_screen.dart';

class _FakeGroupsRepository extends Fake implements GroupsRepository {
  String? lastSearchQuery;
  String? addedUserId;

  @override
  Future<List<MonthlyMemberSearchResult>> searchMonthlyMembers({
    required String groupId,
    required String query,
  }) async {
    lastSearchQuery = query;
    return const [
      MonthlyMemberSearchResult(
        userId: 'member-1',
        name: 'Maria Mensalista',
        phone: '11999999999',
      ),
    ];
  }

  @override
  Future<List<GroupMember>> fetchMembers(String groupId) async => [];

  @override
  Future<void> addMonthlyMember({
    required String groupId,
    required String userId,
    required bool isAdmin,
  }) async {
    addedUserId = userId;
  }
}

void main() {
  testWidgets('searches as the user types and adds the selected member', (
    tester,
  ) async {
    const group = FootballGroup(
      id: 'group-1',
      name: 'Pelada',
      isAdmin: true,
      isMensalista: true,
    );
    final repository = _FakeGroupsRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          groupsRepositoryProvider.overrideWithValue(repository),
          userGroupsProvider.overrideWith((ref) async => [group]),
          groupMembersProvider(group.id).overrideWith((ref) async => []),
        ],
        child: const MaterialApp(home: GroupManagementScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Adicionar mensalista'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Maria');
    await tester.pump(const Duration(milliseconds: 349));

    expect(repository.lastSearchQuery, isNull);

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(repository.lastSearchQuery, 'Maria');
    expect(find.text('Maria Mensalista'), findsOneWidget);

    await tester.tap(find.text('Maria Mensalista'));
    await tester.pumpAndSettle();

    expect(repository.addedUserId, 'member-1');
  });
}
