class MatchPlayerStatistics {
  const MatchPlayerStatistics({
    required this.inscricaoId,
    required this.nome,
    this.usuarioId,
    required this.estatisticasRegistradas,
    required this.participou,
    required this.gols,
    required this.assistencias,
    this.temEventos = false,
    this.notaMedia,
    this.minhaNota,
  });

  final String inscricaoId;
  final String nome;
  final String? usuarioId;
  final bool estatisticasRegistradas;
  final bool participou;
  final int gols;
  final int assistencias;
  final bool temEventos;
  final double? notaMedia;
  final int? minhaNota;

  factory MatchPlayerStatistics.fromMap(Map<String, dynamic> map) {
    return MatchPlayerStatistics(
      inscricaoId: map['inscricao_id'].toString(),
      nome: (map['nome_participante'] as String?) ?? 'Sem nome',
      usuarioId: map['usuario_id']?.toString(),
      estatisticasRegistradas:
          (map['estatisticas_registradas'] as bool?) ?? false,
      participou: (map['participou'] as bool?) ?? false,
      gols: (map['gols'] as num?)?.toInt() ?? 0,
      assistencias: (map['assistencias'] as num?)?.toInt() ?? 0,
      temEventos: (map['tem_eventos'] as bool?) ?? false,
      notaMedia: (map['nota_media'] as num?)?.toDouble(),
      minhaNota: (map['minha_nota'] as num?)?.toInt(),
    );
  }
}

class SeasonRankingEntry {
  const SeasonRankingEntry({
    this.usuarioId,
    required this.nome,
    required this.gols,
    required this.assistencias,
    required this.presencas,
    this.notaMedia,
  });

  final String? usuarioId;
  final String nome;
  final int gols;
  final int assistencias;
  final int presencas;
  final double? notaMedia;

  factory SeasonRankingEntry.fromMap(Map<String, dynamic> map) {
    return SeasonRankingEntry(
      usuarioId: map['usuario_id']?.toString(),
      nome: (map['nome_participante'] as String?) ?? 'Sem nome',
      gols: (map['gols'] as num?)?.toInt() ?? 0,
      assistencias: (map['assistencias'] as num?)?.toInt() ?? 0,
      presencas: (map['presencas'] as num?)?.toInt() ?? 0,
      notaMedia: (map['nota_media'] as num?)?.toDouble(),
    );
  }
}

class SeasonHistoryEntry {
  const SeasonHistoryEntry({
    required this.partidaId,
    required this.dataHora,
    required this.local,
    required this.nome,
    required this.participou,
    required this.gols,
    required this.assistencias,
    this.notaMedia,
  });

  final String partidaId;
  final DateTime dataHora;
  final String local;
  final String nome;
  final bool participou;
  final int gols;
  final int assistencias;
  final double? notaMedia;

  factory SeasonHistoryEntry.fromMap(Map<String, dynamic> map) {
    return SeasonHistoryEntry(
      partidaId: map['partida_id'].toString(),
      dataHora: DateTime.parse(map['data_hora'].toString()),
      local: (map['local'] as String?) ?? '',
      nome: (map['nome_participante'] as String?) ?? 'Sem nome',
      participou: (map['participou'] as bool?) ?? false,
      gols: (map['gols'] as num?)?.toInt() ?? 0,
      assistencias: (map['assistencias'] as num?)?.toInt() ?? 0,
      notaMedia: (map['nota_media'] as num?)?.toDouble(),
    );
  }
}

class MatchAbsence {
  const MatchAbsence({
    required this.inscricaoId,
    required this.usuarioId,
    required this.nome,
    required this.motivo,
    this.detalhe,
  });

  final String inscricaoId;
  final String usuarioId;
  final String nome;
  final String motivo;
  final String? detalhe;

  String get motivoLabel {
    switch (motivo) {
      case 'trabalho':
        return 'Trabalho';
      case 'pessoal_familia':
        return 'Pessoal/Família';
      case 'outro':
        return detalhe?.trim().isNotEmpty == true
            ? 'Outro: ${detalhe!.trim()}'
            : 'Outro motivo';
      case 'sem_motivo':
        return 'Sem motivo';
      default:
        return motivo;
    }
  }

  factory MatchAbsence.fromMap(Map<String, dynamic> map) {
    return MatchAbsence(
      inscricaoId: map['inscricao_id'].toString(),
      usuarioId: map['usuario_id'].toString(),
      nome: (map['nome_participante'] as String?) ?? 'Sem nome',
      motivo: (map['motivo'] as String?) ?? 'sem_motivo',
      detalhe: map['detalhe'] as String?,
    );
  }
}
