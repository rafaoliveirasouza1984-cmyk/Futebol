import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/supabase_constants.dart';
import '../models/app_user.dart';
import '../models/inscricao.dart';
import '../models/live_goal_event.dart';
import '../models/match_award.dart';
import '../models/partida.dart';
import '../models/player_statistics.dart';

class PartidasRepository {
  PartidasRepository(this._client);

  final SupabaseClient _client;

  Stream<List<Partida>> watchPartidas(String groupId) {
    return _client
        .from(SupabaseTables.partidas)
        .stream(primaryKey: ['id'])
        .eq('grupo_id', groupId)
        .order('data_hora', ascending: true)
        .map((rows) => rows.map(Partida.fromMap).toList());
  }

  Stream<Partida?> watchPartida(String partidaId) {
    return _client
        .from(SupabaseTables.partidas)
        .stream(primaryKey: ['id'])
        .eq('id', partidaId)
        .map((rows) => rows.isEmpty ? null : Partida.fromMap(rows.first));
  }

  Stream<List<LiveGoalEvent>> watchGoals(String partidaId) {
    return _client
        .from(SupabaseTables.golsPartida)
        .stream(primaryKey: ['id'])
        .eq('partida_id', partidaId)
        .order('criado_em', ascending: false)
        .map((rows) => rows.map(LiveGoalEvent.fromMap).toList());
  }

  Stream<List<Inscricao>> watchInscricoes(String partidaId) {
    return _client
        .from(SupabaseTables.inscricoes)
        .stream(primaryKey: ['id'])
        .eq('partida_id', partidaId)
        .order('created_at', ascending: true)
        .asyncMap((rows) async {
          final inscriptions = rows.map(Inscricao.fromMap).toList();
          final userIds = inscriptions
              .map((inscription) => inscription.usuarioId)
              .whereType<String>()
              .toSet()
              .toList();
          if (userIds.isEmpty) return inscriptions;

          final photoRows = await _client.rpc(
            SupabaseRpcs.gruposBuscarFotosPartida,
            params: {
              SupabaseRpcParams.partidaId: partidaId,
              SupabaseRpcParams.usuarioIds: userIds,
            },
          ) as List<dynamic>;
          final photoUrls = {
            for (final row in photoRows.cast<Map<String, dynamic>>())
              row['usuario_id'].toString(): row['foto_url'] as String?,
          };

          return inscriptions
              .map(
                (inscription) => inscription.copyWith(
                  fotoUrl: photoUrls[inscription.usuarioId],
                ),
              )
              .toList();
        });
  }

  Future<Map<String, FootballPosition?>> fetchPlayerPositions(
    String groupId,
    List<String> userIds,
  ) async {
    final uniqueIds = userIds.toSet().toList();
    if (uniqueIds.isEmpty) return {};

    final rows = await _client.rpc(
      SupabaseRpcs.gruposBuscarPosicoesJogadores,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.usuarioIds: uniqueIds,
      },
    ) as List<dynamic>;

    return {
      for (final row in rows.cast<Map<String, dynamic>>())
        row['id'].toString():
            FootballPosition.fromString(row['posicao'] as String?),
    };
  }

  Future<void> criarPartida({
    required String groupId,
    required DateTime dataHora,
    required String local,
    required double valorAvulso,
    required int limiteVagas,
    required int limiteConvidadosPorMensalista,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposCriarPartida,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.dataHora: dataHora.toUtc().toIso8601String(),
        SupabaseRpcParams.local: local.trim(),
        SupabaseRpcParams.valorAvulso: valorAvulso,
        SupabaseRpcParams.limiteVagas: limiteVagas,
        SupabaseRpcParams.limiteConvidadosPorMensalista:
            limiteConvidadosPorMensalista,
      },
    );
  }

  Future<void> atualizarStatusPartida({
    required String groupId,
    required String partidaId,
    required PartidaStatus novoStatus,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposAtualizarStatusPartida,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.novoStatus: novoStatus.value,
      },
    );
  }

  Future<void> inscreverMensalista({
    required String groupId,
    required String partidaId,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposInscreverMensalista,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
      },
    );
  }

  Future<void> inscreverConvidado({
    required String groupId,
    required String partidaId,
    required String nomeConvidado,
    required FootballPosition posicao,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposInscreverConvidado,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.nomeParticipante: nomeConvidado.trim(),
        SupabaseRpcParams.posicao: posicao.value,
      },
    );
  }

  Future<void> adminRemoverParticipante({
    required String groupId,
    required String partidaId,
    required String inscricaoId,
    required bool promoverProximo,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposAdminRemoverParticipante,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.inscricaoId: inscricaoId,
        SupabaseRpcParams.promoverProximo: promoverProximo,
      },
    );
  }

  Future<void> definirPresencaMensalista({
    required String groupId,
    required String partidaId,
    required bool vaiComparecer,
    String? motivo,
    String? detalhe,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposMensalistaDefinirPresenca,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.vaiComparecer: vaiComparecer,
        SupabaseRpcParams.motivo: motivo,
        SupabaseRpcParams.detalhe: detalhe,
      },
    );
  }

  Future<List<MatchAbsence>> fetchAbsences(
    String groupId,
    String partidaId,
  ) async {
    final rows = await _client.rpc(
      SupabaseRpcs.gruposBuscarAusenciasPartida,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
      },
    );
    return _rpcRows(rows).map(MatchAbsence.fromMap).toList();
  }

  Future<List<MatchPlayerStatistics>> fetchMatchStatistics(
    String groupId,
    String partidaId,
  ) async {
    final rows = await _client.rpc(
      SupabaseRpcs.gruposBuscarEstatisticasPartida,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
      },
    );
    return _rpcRows(rows).map(MatchPlayerStatistics.fromMap).toList();
  }

  Future<MatchVotingOptions> fetchMatchVotingOptions(
    String groupId,
    String partidaId,
  ) async {
    final rows = await _client.rpc(
      SupabaseRpcs.gruposBuscarOpcoesVotacaoPartida,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
      },
    );
    return MatchVotingOptions.fromRows(_rpcRows(rows));
  }

  Future<List<MatchAward>> fetchMatchAwards(
    String groupId,
    String partidaId,
  ) async {
    final rows = await _client.rpc(
      SupabaseRpcs.gruposBuscarDestaquesPartida,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
      },
    );
    return _rpcRows(rows).map(MatchAward.fromMap).toList();
  }

  Future<void> saveMatchStatistics({
    required String groupId,
    required String partidaId,
    required List<Map<String, dynamic>> statistics,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposAdminSalvarEstatisticasPartida,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.estatisticas: statistics,
      },
    );
  }

  Future<void> submitPlayerRatings({
    required String groupId,
    required String partidaId,
    required List<Map<String, dynamic>> ratings,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposRegistrarAvaliacoesJogadores,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.avaliacoes: ratings,
      },
    );
  }

  Future<List<SeasonRankingEntry>> fetchSeasonRanking(
    String groupId,
    int year,
  ) async {
    final rows = await _client.rpc(
      SupabaseRpcs.gruposBuscarRankingTemporada,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.ano: year,
      },
    );
    return _rpcRows(rows).map(SeasonRankingEntry.fromMap).toList();
  }

  Future<List<SeasonHistoryEntry>> fetchSeasonHistory(
    String groupId,
    int year,
  ) async {
    final rows = await _client.rpc(
      SupabaseRpcs.gruposBuscarHistoricoTemporada,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.ano: year,
      },
    );
    return _rpcRows(rows).map(SeasonHistoryEntry.fromMap).toList();
  }

  Future<void> registerLiveGoal({
    required String groupId,
    required String partidaId,
    required String scorerInscriptionId,
    String? assisterInscriptionId,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposRegistrarGol,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.autorInscricaoId: scorerInscriptionId,
        SupabaseRpcParams.assistenteInscricaoId: assisterInscriptionId,
      },
    );
  }

  Future<void> removeLiveGoal({
    required String groupId,
    required String partidaId,
    required String goalId,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposRemoverGol,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.golId: goalId,
      },
    );
  }

  List<Map<String, dynamic>> _rpcRows(dynamic result) {
    if (result is! List) {
      throw const FormatException('Resposta inesperada do Supabase.');
    }
    return result.cast<Map<String, dynamic>>();
  }
}
