class LiveGoalEvent {
  const LiveGoalEvent({
    required this.id,
    required this.partidaId,
    required this.autorInscricaoId,
    this.assistenteInscricaoId,
    required this.criadoEm,
  });

  final String id;
  final String partidaId;
  final String autorInscricaoId;
  final String? assistenteInscricaoId;
  final DateTime criadoEm;

  factory LiveGoalEvent.fromMap(Map<String, dynamic> map) {
    return LiveGoalEvent(
      id: map['id'].toString(),
      partidaId: map['partida_id'].toString(),
      autorInscricaoId: map['autor_inscricao_id'].toString(),
      assistenteInscricaoId: map['assistente_inscricao_id']?.toString(),
      criadoEm: DateTime.parse(map['criado_em'].toString()),
    );
  }
}
