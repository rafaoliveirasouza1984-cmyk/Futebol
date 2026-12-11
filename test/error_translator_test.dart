import 'package:flutter_test/flutter_test.dart';
import 'package:futebol_racha/core/errors/error_translator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('translateSupabaseError', () {
    test('translates invalid login credentials', () {
      const error = AuthException('Invalid login credentials');
      expect(
        translateSupabaseError(error),
        'E-mail ou senha incorretos.',
      );
    });

    test('translates closed match postgrest exception', () {
      const error = PostgrestException(message: 'Match is closed');
      expect(
        translateSupabaseError(error),
        'Esta partida está fechada para novas inscrições.',
      );
    });

    test('preserves Portuguese guest limit message from RPC', () {
      const error = PostgrestException(
        message: 'Limite de convidados por mensalista atingido.',
      );
      expect(
        translateSupabaseError(error),
        'Limite de convidados por mensalista atingido.',
      );
    });

    test('translates duplicate entry code 23505', () {
      const error = PostgrestException(
        message: 'duplicate key value violates unique constraint',
        code: '23505',
      );
      expect(
        translateSupabaseError(error),
        'Este participante já está inscrito nesta partida.',
      );
    });

    test('translates Realtime subscription errors', () {
      final error = Exception(
        'RealtimeSubscribeException(status: channelError, details: '
        'Unable to subscribe to changes with given parameters: table: partidas)',
      );
      expect(
        translateSupabaseError(error),
        'Não foi possível conectar às atualizações em tempo real. '
        'Confira se o Realtime está habilitado para as tabelas do app no '
        'Supabase e tente novamente.',
      );
    });
  });
}
