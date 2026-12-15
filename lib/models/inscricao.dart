import 'app_user.dart';

enum TipoParticipante {
  mensalista('mensalista'),
  convidado('convidado');

  const TipoParticipante(this.value);
  final String value;

  String get label {
    switch (this) {
      case TipoParticipante.mensalista:
        return 'Mensalista';
      case TipoParticipante.convidado:
        return 'Convidado';
    }
  }

  static TipoParticipante fromString(String? raw) {
    return TipoParticipante.values.firstWhere(
      (tipo) => tipo.value == raw,
      orElse: () => TipoParticipante.mensalista,
    );
  }
}

enum StatusLista {
  confirmado('confirmado'),
  espera('espera'),
  recusado('recusado');

  const StatusLista(this.value);
  final String value;

  static StatusLista fromString(String? raw) {
    return StatusLista.values.firstWhere(
      (status) => status.value == raw,
      orElse: () => StatusLista.confirmado,
    );
  }
}

class Inscricao {
  const Inscricao({
    required this.id,
    required this.partidaId,
    this.usuarioId,
    required this.nomeParticipante,
    this.fotoUrl,
    this.posicao,
    required this.tipo,
    this.adicionadoPor,
    required this.statusLista,
    required this.createdAt,
  });

  final String id;
  final String partidaId;
  final String? usuarioId;
  final String nomeParticipante;
  final String? fotoUrl;
  final FootballPosition? posicao;
  final TipoParticipante tipo;
  final String? adicionadoPor;
  final StatusLista statusLista;
  final DateTime createdAt;

  bool get isConfirmado => statusLista == StatusLista.confirmado;
  bool get isEspera => statusLista == StatusLista.espera;
  bool get isRecusado => statusLista == StatusLista.recusado;
  bool get isConvidado => tipo == TipoParticipante.convidado;

  Inscricao copyWith({String? fotoUrl}) {
    return Inscricao(
      id: id,
      partidaId: partidaId,
      usuarioId: usuarioId,
      nomeParticipante: nomeParticipante,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      posicao: posicao,
      tipo: tipo,
      adicionadoPor: adicionadoPor,
      statusLista: statusLista,
      createdAt: createdAt,
    );
  }

  factory Inscricao.fromMap(Map<String, dynamic> map) {
    return Inscricao(
      id: map['id'].toString(),
      partidaId: map['partida_id'].toString(),
      usuarioId: map['usuario_id']?.toString(),
      nomeParticipante: (map['nome_participante'] as String?) ?? 'Sem nome',
      fotoUrl: map['foto_url'] as String?,
      posicao: FootballPosition.fromString(map['posicao'] as String?),
      tipo: TipoParticipante.fromString(map['tipo'] as String?),
      adicionadoPor: map['adicionado_por']?.toString(),
      statusLista: StatusLista.fromString(map['status_lista'] as String?),
      createdAt: DateTime.parse(map['created_at'].toString()),
    );
  }
}
