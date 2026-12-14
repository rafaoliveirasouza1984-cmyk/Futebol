class MatchAward {
  const MatchAward({
    required this.category,
    required this.inscriptionId,
    required this.playerName,
    required this.value,
  });

  final String category;
  final String inscriptionId;
  final String playerName;
  final double value;

  factory MatchAward.fromMap(Map<String, dynamic> map) {
    return MatchAward(
      category: map['categoria'].toString(),
      inscriptionId: map['inscricao_id'].toString(),
      playerName: (map['nome_participante'] as String?) ?? 'Sem nome',
      value: (map['valor'] as num?)?.toDouble() ?? 0,
    );
  }
}

class MatchVotingOptions {
  const MatchVotingOptions({
    required this.defenderInscriptionIds,
    this.bolaMurchaInscriptionId,
    this.xerifaoInscriptionId,
  });

  final List<String> defenderInscriptionIds;
  final String? bolaMurchaInscriptionId;
  final String? xerifaoInscriptionId;

  factory MatchVotingOptions.fromRows(List<Map<String, dynamic>> rows) {
    String? bolaMurcha;
    String? xerifao;
    final defenders = <String>[];

    for (final row in rows) {
      final inscriptionId = row['inscricao_id'].toString();
      if (row['posicao'] == 'zagueiro') defenders.add(inscriptionId);
      if (row['bola_murcha'] == true) bolaMurcha = inscriptionId;
      if (row['xerifao'] == true) xerifao = inscriptionId;
    }

    return MatchVotingOptions(
      defenderInscriptionIds: defenders,
      bolaMurchaInscriptionId: bolaMurcha,
      xerifaoInscriptionId: xerifao,
    );
  }
}
