import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/supabase_constants.dart';
import '../models/app_user.dart';
import '../models/inscricao.dart';
import '../models/partida.dart';
import '../models/player_statistics.dart';

class PartidasRepository {
  PartidasRepository(this._client);

  final SupabaseClient _client;

  Stream<List<Partida>> watchPartidas() {
    return _client
        .from(SupabaseTables.partidas)
        .stream(primaryKey: ['id'])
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

  Stream<List<Inscricao>> watchInscricoes(String partidaId) {
    return _client
        .from(SupabaseTables.inscricoes)
        .stream(primaryKey: ['id'])
        .eq('partida_id', partidaId)
        .order('created_at', ascending: true)
        .map((rows) => rows.map(Inscricao.fromMap).toList());
  }

  Future<Map<String, FootballPosition?>> fetchPlayerPositions(
    List<String> userIds,
  ) async {
    final uniqueIds = userIds.toSet().toList();
    if (uniqueIds.isEmpty) return {};

    final rows = await _client.rpc(
      SupabaseRpcs.buscarPosicoesDosJogadores,
      params: {SupabaseRpcParams.usuarioIds: uniqueIds},
    ) as List<dynamic>;

    return {
      for (final row in rows.cast<Map<String, dynamic>>())
        row['id'].toString():
            FootballPosition.fromString(row['posicao'] as String?),
    };
  }

  Future<void> criarPartida({
    required DateTime dataHora,
    required String local,
    required double valorAvulso,
    required int limiteVagas,
    required int limiteConvidadosPorMensalista,
  }) async {
    await _client.from(SupabaseTables.partidas).insert({
      'data_hora': dataHora.toUtc().toIso8601String(),
      'local': local.trim(),
      'valor_avulso': valorAvulso,
      'limite_vagas': limiteVagas,
      'limite_convidados_por_mensalista': limiteConvidadosPorMensalista,
      'status': PartidaStatus.aberta.value,
    });
  }

  Future<void> atualizarStatusPartida({
    required String partidaId,
    required PartidaStatus novoStatus,
  }) async {
    await _client
        .from(SupabaseTables.partidas)
        .update({'status': novoStatus.value}).eq('id', partidaId);
  }

  Future<void> inscreverMensalista(String partidaId) async {
    await _client.rpc(
      SupabaseRpcs.inscreverParticipante,
      params: {
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.tipo: TipoParticipante.mensalista.value,
      },
    );
  }

  Future<void> inscreverConvidado({
    required String partidaId,
    required String nomeConvidado,
    required FootballPosition posicao,
  }) async {
    await _client.rpc(
      SupabaseRpcs.inscreverConvidadoComPosicao,
      params: {
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.nomeParticipante: nomeConvidado.trim(),
        SupabaseRpcParams.posicao: posicao.value,
      },
    );
  }

  Future<void> adminRemoverParticipante({
    required String inscricaoId,
    required bool promoverProximo,
  }) async {
    await _client.rpc(
      SupabaseRpcs.adminRemoverParticipante,
      params: {
        SupabaseRpcParams.inscricaoId: inscricaoId,
        SupabaseRpcParams.promoverProximo: promoverProximo,
      },
    );
  }

  Future<void> definirPresencaMensalista({
    required String partidaId,
    required bool vaiComparecer,
    String? motivo,
    String? detalhe,
  }) async {
    await _client.rpc(
      SupabaseRpcs.mensalistaDefinirPresenca,
      params: {
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.vaiComparecer: vaiComparecer,
        SupabaseRpcParams.motivo: motivo,
        SupabaseRpcParams.detalhe: detalhe,
      },
    );
  }

  Future<List<MatchAbsence>> fetchAbsences(String partidaId) async {
    final rows = await _client.rpc(
      SupabaseRpcs.buscarAusenciasPartida,
      params: {SupabaseRpcParams.partidaId: partidaId},
    );
    return _rpcRows(rows).map(MatchAbsence.fromMap).toList();
  }

  Future<List<MatchPlayerStatistics>> fetchMatchStatistics(
    String partidaId,
  ) async {
    final rows = await _client.rpc(
      SupabaseRpcs.buscarEstatisticasPartida,
      params: {SupabaseRpcParams.partidaId: partidaId},
    );
    return _rpcRows(rows).map(MatchPlayerStatistics.fromMap).toList();
  }

  Future<void> saveMatchStatistics({
    required String partidaId,
    required List<Map<String, dynamic>> statistics,
  }) async {
    await _client.rpc(
      SupabaseRpcs.adminSalvarEstatisticasPartida,
      params: {
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.estatisticas: statistics,
      },
    );
  }

  Future<void> submitPlayerRatings({
    required String partidaId,
    required List<Map<String, dynamic>> ratings,
  }) async {
    await _client.rpc(
      SupabaseRpcs.registrarAvaliacoesJogadores,
      params: {
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.avaliacoes: ratings,
      },
    );
  }

  Future<List<SeasonRankingEntry>> fetchSeasonRanking(int year) async {
    final rows = await _client.rpc(
      SupabaseRpcs.buscarRankingTemporada,
      params: {SupabaseRpcParams.ano: year},
    );
    return _rpcRows(rows).map(SeasonRankingEntry.fromMap).toList();
  }

  Future<List<SeasonHistoryEntry>> fetchSeasonHistory(int year) async {
    final rows = await _client.rpc(
      SupabaseRpcs.buscarHistoricoTemporada,
      params: {SupabaseRpcParams.ano: year},
    );
    return _rpcRows(rows).map(SeasonHistoryEntry.fromMap).toList();
  }

  List<Map<String, dynamic>> _rpcRows(dynamic result) {
    if (result is! List) {
      throw const FormatException('Resposta inesperada do Supabase.');
    }
    return result.cast<Map<String, dynamic>>();
  }
}
