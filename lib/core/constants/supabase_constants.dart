/// Centralizes Supabase table, column, and RPC identifiers.
abstract final class SupabaseTables {
  static const String users = 'users';
  static const String partidas = 'partidas';
  static const String inscricoes = 'inscricoes';
}

abstract final class SupabaseRpcs {
  static const String inscreverParticipante = 'inscrever_participante';
  static const String adminRemoverParticipante = 'admin_remover_participante';
}

/// Parameter keys expected by the Supabase PostgreSQL RPCs.
/// Adjust `nomeParticipante` here if your SQL function uses a different
/// parameter name (e.g. `p_nome` or `p_nome_convidado`).
abstract final class SupabaseRpcParams {
  static const String partidaId = 'p_partida_id';
  static const String tipo = 'p_tipo';
  static const String nomeParticipante = 'p_nome_participante';
  static const String inscricaoId = 'p_inscricao_id';
  static const String promoverProximo = 'p_promover_proximo';
}
