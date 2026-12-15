import 'package:flutter_test/flutter_test.dart';
import 'package:futebol_racha/models/app_user.dart';
import 'package:futebol_racha/models/inscricao.dart';
import 'package:futebol_racha/models/live_goal_event.dart';
import 'package:futebol_racha/models/partida.dart';
import 'package:futebol_racha/models/player_statistics.dart';

void main() {
  group('AppUser', () {
    test('parses admin user with ativo true', () {
      final user = AppUser.fromMap({
        'id': 'user-1',
        'nome': 'Rafael',
        'telefone': '11999999999',
        'foto_url': null,
        'role': 'admin',
        'ativo': true,
      });

      expect(user.id, 'user-1');
      expect(user.nome, 'Rafael');
      expect(user.isAdmin, isTrue);
      expect(user.ativo, isTrue);
      expect(user.posicao, isNull);
      expect(user.clubeFavorito, isNull);
    });

    test('parses position and favorite club', () {
      final user = AppUser.fromMap({
        'id': 'user-3',
        'nome': 'Mariana',
        'posicao': 'meia',
        'clube_favorito': 'Flamengo',
        'role': 'mensalista',
        'ativo': true,
      });

      expect(user.posicao, FootballPosition.meia);
      expect(user.clubeFavorito, 'Flamengo');
      expect(user.toMap()['posicao'], 'meia');
      expect(user.toMap()['clube_favorito'], 'Flamengo');
    });

    test('treats unknown positions as unset', () {
      final user = AppUser.fromMap({
        'id': 'user-4',
        'nome': 'Carlos',
        'posicao': 'técnico',
        'role': 'mensalista',
        'ativo': true,
      });

      expect(user.posicao, isNull);
    });

    test('defaults unknown role to mensalista and missing ativo to false', () {
      final user = AppUser.fromMap({
        'id': 'user-2',
        'nome': 'Carlos',
      });

      expect(user.role, UserRole.mensalista);
      expect(user.isAdmin, isFalse);
      expect(user.ativo, isFalse);
    });
  });

  group('Partida', () {
    test('parses numeric and string valor_avulso', () {
      final partida = Partida.fromMap({
        'id': 'p-1',
        'grupo_id': 'group-1',
        'data_hora': '2026-12-10T22:00:00Z',
        'local': 'Arena Central',
        'valor_avulso': '30.50',
        'limite_vagas': 14,
        'limite_convidados_por_mensalista': 2,
        'status': 'aberta',
      });

      expect(partida.local, 'Arena Central');
      expect(partida.valorAvulso, 30.50);
      expect(partida.limiteVagas, 14);
      expect(partida.isAberta, isTrue);
    });
  });

  group('Inscricao', () {
    test('parses convidado in fila de espera', () {
      final inscricao = Inscricao.fromMap({
        'id': 'ins-1',
        'partida_id': 'p-1',
        'usuario_id': null,
        'nome_participante': 'Lucas Convidado',
        'posicao': 'atacante',
        'tipo': 'convidado',
        'adicionado_por': 'user-2',
        'status_lista': 'espera',
        'created_at': '2026-12-08T18:00:00Z',
      });

      expect(inscricao.isConvidado, isTrue);
      expect(inscricao.posicao, FootballPosition.atacante);
      expect(inscricao.isEspera, isTrue);
      expect(inscricao.isConfirmado, isFalse);
      expect(inscricao.adicionadoPor, 'user-2');
    });

    test('parses a mensalista profile photo', () {
      final inscricao = Inscricao.fromMap({
        'id': 'ins-2',
        'partida_id': 'p-1',
        'usuario_id': 'user-3',
        'nome_participante': 'Mariana',
        'foto_url': 'https://example.com/mariana.png',
        'tipo': 'mensalista',
        'status_lista': 'confirmado',
        'created_at': '2026-12-08T18:00:00Z',
      });

      expect(inscricao.fotoUrl, 'https://example.com/mariana.png');
      expect(inscricao.copyWith().fotoUrl, inscricao.fotoUrl);
    });
  });

  group('Player statistics', () {
    test('parses match performance and optional average rating', () {
      final statistics = MatchPlayerStatistics.fromMap({
        'inscricao_id': 'ins-1',
        'usuario_id': 'user-1',
        'nome_participante': 'Rafael',
        'estatisticas_registradas': true,
        'participou': true,
        'gols': 2,
        'assistencias': 1,
        'tem_eventos': true,
        'nota_media': 8.5,
        'minha_nota': 9,
      });

      expect(statistics.nome, 'Rafael');
      expect(statistics.estatisticasRegistradas, isTrue);
      expect(statistics.gols, 2);
      expect(statistics.assistencias, 1);
      expect(statistics.temEventos, isTrue);
      expect(statistics.notaMedia, 8.5);
      expect(statistics.minhaNota, 9);
    });

    test('formats custom absence reasons for display', () {
      final absence = MatchAbsence.fromMap({
        'inscricao_id': 'ins-2',
        'usuario_id': 'user-2',
        'nome_participante': 'Ana',
        'motivo': 'outro',
        'detalhe': 'Consulta médica',
      });

      expect(absence.motivoLabel, 'Outro: Consulta médica');
    });
  });

  test('parses a live goal with its optional assist', () {
    final event = LiveGoalEvent.fromMap({
      'id': 'goal-1',
      'partida_id': 'match-1',
      'autor_inscricao_id': 'ins-1',
      'assistente_inscricao_id': 'ins-2',
      'criado_em': '2026-12-10T20:30:00Z',
    });

    expect(event.autorInscricaoId, 'ins-1');
    expect(event.assistenteInscricaoId, 'ins-2');
    expect(event.criadoEm, DateTime.utc(2026, 12, 10, 20, 30));
  });
}
