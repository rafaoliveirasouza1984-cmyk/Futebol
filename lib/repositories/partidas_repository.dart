import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/supabase_constants.dart';
import '../models/inscricao.dart';
import '../models/partida.dart';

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
  }) async {
    await _client.rpc(
      SupabaseRpcs.inscreverParticipante,
      params: {
        SupabaseRpcParams.partidaId: partidaId,
        SupabaseRpcParams.tipo: TipoParticipante.convidado.value,
        SupabaseRpcParams.nomeParticipante: nomeConvidado.trim(),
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
}
