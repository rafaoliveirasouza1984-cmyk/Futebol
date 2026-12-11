enum PartidaStatus {
  aberta('aberta'),
  fechada('fechada'),
  finalizada('finalizada');

  const PartidaStatus(this.value);
  final String value;

  String get label {
    switch (this) {
      case PartidaStatus.aberta:
        return 'Aberta';
      case PartidaStatus.fechada:
        return 'Fechada';
      case PartidaStatus.finalizada:
        return 'Finalizada';
    }
  }

  static PartidaStatus fromString(String? raw) {
    return PartidaStatus.values.firstWhere(
      (status) => status.value == raw,
      orElse: () => PartidaStatus.aberta,
    );
  }
}

class Partida {
  const Partida({
    required this.id,
    required this.grupoId,
    required this.dataHora,
    required this.local,
    required this.valorAvulso,
    required this.limiteVagas,
    required this.limiteConvidadosPorMensalista,
    required this.status,
  });

  final String id;
  final String grupoId;
  final DateTime dataHora;
  final String local;
  final double valorAvulso;
  final int limiteVagas;
  final int limiteConvidadosPorMensalista;
  final PartidaStatus status;

  bool get isAberta => status == PartidaStatus.aberta;
  bool get isFechada => status == PartidaStatus.fechada;
  bool get isFinalizada => status == PartidaStatus.finalizada;

  factory Partida.fromMap(Map<String, dynamic> map) {
    final rawValor = map['valor_avulso'];
    final valor = rawValor is num
        ? rawValor.toDouble()
        : double.tryParse(rawValor?.toString() ?? '0') ?? 0.0;

    return Partida(
      id: map['id'].toString(),
      grupoId: map['grupo_id'].toString(),
      dataHora: DateTime.parse(map['data_hora'].toString()),
      local: (map['local'] as String?) ?? '',
      valorAvulso: valor,
      limiteVagas: (map['limite_vagas'] as num?)?.toInt() ?? 0,
      limiteConvidadosPorMensalista:
          (map['limite_convidados_por_mensalista'] as num?)?.toInt() ?? 0,
      status: PartidaStatus.fromString(map['status'] as String?),
    );
  }

  Map<String, dynamic> toInsertMap() {
    return {
      'grupo_id': grupoId,
      'data_hora': dataHora.toUtc().toIso8601String(),
      'local': local,
      'valor_avulso': valorAvulso,
      'limite_vagas': limiteVagas,
      'limite_convidados_por_mensalista': limiteConvidadosPorMensalista,
      'status': status.value,
    };
  }
}
