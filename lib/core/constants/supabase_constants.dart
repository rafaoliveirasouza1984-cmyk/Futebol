/// Centralizes Supabase table, column, and RPC identifiers.
abstract final class SupabaseTables {
  static const String users = 'users';
  static const String partidas = 'partidas';
  static const String inscricoes = 'inscricoes';
}

abstract final class SupabaseStorageBuckets {
  static const String profilePhotos = 'profile-photos';
}

abstract final class SupabaseRpcs {
  static const String inscreverParticipante = 'inscrever_participante';
  static const String inscreverConvidadoComPosicao =
      'inscrever_convidado_com_posicao';
  static const String buscarPosicoesDosJogadores =
      'admin_buscar_posicoes_jogadores';
  static const String adminRemoverParticipante = 'admin_remover_participante';
  static const String mensalistaDefinirPresenca = 'mensalista_definir_presenca';
  static const String buscarAusenciasPartida = 'buscar_ausencias_partida';
  static const String adminSalvarEstatisticasPartida =
      'admin_salvar_estatisticas_partida';
  static const String buscarEstatisticasPartida = 'buscar_estatisticas_partida';
  static const String registrarAvaliacoesJogadores =
      'registrar_avaliacoes_jogadores';
  static const String buscarRankingTemporada = 'buscar_ranking_temporada';
  static const String buscarHistoricoTemporada = 'buscar_historico_temporada';
}

/// Parameter keys expected by the Supabase PostgreSQL RPCs.
/// Adjust `nomeParticipante` here if your SQL function uses a different
/// parameter name (e.g. `p_nome` or `p_nome_convidado`).
abstract final class SupabaseRpcParams {
  static const String partidaId = 'p_partida_id';
  static const String tipo = 'p_tipo';
  static const String nomeParticipante = 'p_nome_participante';
  static const String posicao = 'p_posicao';
  static const String usuarioIds = 'p_usuario_ids';
  static const String inscricaoId = 'p_inscricao_id';
  static const String promoverProximo = 'p_promover_proximo';
  static const String vaiComparecer = 'p_vai_comparecer';
  static const String motivo = 'p_motivo';
  static const String detalhe = 'p_detalhe';
  static const String estatisticas = 'p_estatisticas';
  static const String avaliacoes = 'p_avaliacoes';
  static const String ano = 'p_ano';
}
