import 'package:flutter_test/flutter_test.dart';
import 'package:futebol_racha/models/app_user.dart';
import 'package:futebol_racha/models/inscricao.dart';
import 'package:futebol_racha/models/partida.dart';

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
        'tipo': 'convidado',
        'adicionado_por': 'user-2',
        'status_lista': 'espera',
        'created_at': '2026-12-08T18:00:00Z',
      });

      expect(inscricao.isConvidado, isTrue);
      expect(inscricao.isEspera, isTrue);
      expect(inscricao.isConfirmado, isFalse);
      expect(inscricao.adicionadoPor, 'user-2');
    });
  });
}
