import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/inscricao.dart';
import '../models/live_goal_event.dart';
import '../models/match_award.dart';
import '../models/partida.dart';
import '../repositories/partidas_repository.dart';
import 'groups_provider.dart';
import 'supabase_provider.dart';

final partidasRepositoryProvider = Provider<PartidasRepository>((ref) {
  return PartidasRepository(ref.watch(supabaseClientProvider));
});

final partidasStreamProvider = StreamProvider.autoDispose<List<Partida>>((ref) {
  final group = ref.watch(currentGroupProvider);
  if (group == null) return const Stream.empty();
  return ref.watch(partidasRepositoryProvider).watchPartidas(group.id);
});

final showFinalizadasProvider = StateProvider<bool>((ref) => false);

final filteredPartidasProvider =
    Provider.autoDispose<AsyncValue<List<Partida>>>((ref) {
  final partidasAsync = ref.watch(partidasStreamProvider);
  final showFinalizadas = ref.watch(showFinalizadasProvider);

  return partidasAsync.whenData((partidas) {
    if (showFinalizadas) return partidas;
    return partidas.where((p) => !p.isFinalizada).toList();
  });
});

final partidaStreamProvider =
    StreamProvider.autoDispose.family<Partida?, String>((ref, partidaId) {
  return ref.watch(partidasRepositoryProvider).watchPartida(partidaId);
});

final inscricoesStreamProvider = StreamProvider.autoDispose
    .family<List<Inscricao>, String>((ref, partidaId) {
  return ref.watch(partidasRepositoryProvider).watchInscricoes(partidaId);
});

final liveGoalEventsStreamProvider =
    StreamProvider.autoDispose.family<List<LiveGoalEvent>, String>(
  (ref, partidaId) {
    return ref.watch(partidasRepositoryProvider).watchGoals(partidaId);
  },
);

final matchAwardsProvider = FutureProvider.autoDispose.family<
    List<MatchAward>,
    ({String groupId, String partidaId})>((ref, query) {
  return ref.watch(partidasRepositoryProvider).fetchMatchAwards(
        query.groupId,
        query.partidaId,
      );
});
