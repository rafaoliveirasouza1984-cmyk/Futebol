/// Centralizes Supabase table, column, and RPC identifiers.
abstract final class SupabaseTables {
  static const String users = 'users';
  static const String partidas = 'partidas';
  static const String inscricoes = 'inscricoes';
  static const String grupos = 'grupos';
  static const String grupoMembros = 'grupo_membros';
  static const String golsPartida = 'partida_gols';
}

abstract final class SupabaseStorageBuckets {
  static const String profilePhotos = 'profile-photos';
}

abstract final class SupabaseRpcs {
  static const String gruposListarMeus = 'grupos_listar_meus';
  static const String gruposListarMembros = 'grupos_listar_membros';
  static const String gruposBuscarMensalistas = 'grupos_buscar_mensalistas';
  static const String gruposCriar = 'grupos_criar';
  static const String gruposAdicionarMensalista = 'grupos_adicionar_mensalista';
  static const String gruposCriarConvite = 'grupos_criar_convite';
  static const String gruposEntrarPorConvite = 'grupos_entrar_por_convite';
  static const String gruposFinanceiroDefinirMensalidade =
      'grupos_financeiro_definir_mensalidade';
  static const String gruposFinanceiroRegistrarPagamento =
      'grupos_financeiro_registrar_pagamento';
  static const String gruposFinanceiroListarMembros =
      'grupos_financeiro_listar_membros';
  static const String gruposFinanceiroMensalidadesPendentes =
      'grupos_financeiro_mensalidades_pendentes';
  static const String gruposDefinirAdministrador =
      'grupos_definir_administrador';
  static const String gruposRemoverMembro = 'grupos_remover_membro';
  static const String gruposCriarPartida = 'grupos_criar_partida';
  static const String gruposAtualizarStatusPartida =
      'grupos_atualizar_status_partida';
  static const String gruposInscreverMensalista = 'grupos_inscrever_mensalista';
  static const String gruposInscreverConvidado = 'grupos_inscrever_convidado';
  static const String gruposAdminRemoverParticipante =
      'grupos_admin_remover_participante';
  static const String gruposBuscarPosicoesJogadores =
      'grupos_buscar_posicoes_jogadores';
  static const String gruposBuscarFotosPartida = 'grupos_buscar_fotos_partida';
  static const String gruposMensalistaDefinirPresenca =
      'grupos_mensalista_definir_presenca';
  static const String gruposBuscarAusenciasPartida =
      'grupos_buscar_ausencias_partida';
  static const String gruposAdminSalvarEstatisticasPartida =
      'grupos_admin_salvar_estatisticas_partida';
  static const String gruposBuscarEstatisticasPartida =
      'grupos_buscar_estatisticas_partida';
  static const String gruposRegistrarAvaliacoesJogadores =
      'grupos_registrar_avaliacoes_jogadores';
  static const String gruposBuscarOpcoesVotacaoPartida =
      'grupos_buscar_opcoes_votacao_partida';
  static const String gruposBuscarDestaquesPartida =
      'grupos_buscar_destaques_partida';
  static const String gruposBuscarRankingTemporada =
      'grupos_buscar_ranking_temporada';
  static const String gruposBuscarHistoricoTemporada =
      'grupos_buscar_historico_temporada';
  static const String gruposRegistrarGol = 'grupos_registrar_gol';
  static const String gruposRemoverGol = 'grupos_remover_gol';
}

/// Parameter keys expected by the Supabase PostgreSQL RPCs.
/// Adjust `nomeParticipante` here if your SQL function uses a different
/// parameter name (e.g. `p_nome` or `p_nome_convidado`).
abstract final class SupabaseRpcParams {
  static const String partidaId = 'p_partida_id';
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
  static const String grupoId = 'p_grupo_id';
  static const String usuarioId = 'p_usuario_id';
  static const String administrador = 'p_administrador';
  static const String codigo = 'p_codigo';
  static const String valorMensal = 'p_valor_mensal';
  static const String competencia = 'p_competencia';
  static const String nome = 'p_nome';
  static const String busca = 'p_busca';
  static const String dataHora = 'p_data_hora';
  static const String local = 'p_local';
  static const String valorAvulso = 'p_valor_avulso';
  static const String limiteVagas = 'p_limite_vagas';
  static const String limiteConvidadosPorMensalista =
      'p_limite_convidados_por_mensalista';
  static const String novoStatus = 'p_status';
  static const String autorInscricaoId = 'p_autor_inscricao_id';
  static const String assistenteInscricaoId = 'p_assistente_inscricao_id';
  static const String golId = 'p_gol_id';
}
