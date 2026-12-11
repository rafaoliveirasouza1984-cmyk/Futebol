import 'dart:io';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Translates Supabase Auth/PostgREST exceptions into user-friendly Portuguese messages.
String translateSupabaseError(Object error) {
  if (error is AuthException) {
    return _translateAuthMessage(error.message);
  }

  if (error is PostgrestException) {
    return _translatePostgrestException(error);
  }

  if (error is SocketException) {
    return 'Sem conexão com a internet. Verifique sua rede e tente novamente.';
  }

  final raw = error.toString().replaceFirst('Exception: ', '').trim();
  final lower = raw.toLowerCase();
  if (lower.contains('realtimesubscribeexception') ||
      lower.contains('unable to subscribe to changes')) {
    return 'Não foi possível conectar às atualizações em tempo real. '
        'Confira se o Realtime está habilitado para as tabelas do app no '
        'Supabase e tente novamente.';
  }
  if (raw.isEmpty) {
    return 'Ocorreu um erro inesperado. Tente novamente.';
  }
  return raw;
}

String _translateAuthMessage(String message) {
  final lower = message.toLowerCase();

  if (lower.contains('invalid login credentials')) {
    return 'E-mail ou senha incorretos.';
  }
  if (lower.contains('email not confirmed')) {
    return 'Confirme seu e-mail antes de fazer login.';
  }
  if (lower.contains('user already registered') ||
      lower.contains('already been registered')) {
    return 'Este e-mail já está cadastrado.';
  }
  if (lower.contains('password should be at least')) {
    return 'A senha deve ter pelo menos 6 caracteres.';
  }
  if (lower.contains('unable to validate email address') ||
      lower.contains('invalid email')) {
    return 'Informe um endereço de e-mail válido.';
  }
  if (lower.contains('too many requests') || lower.contains('rate limit')) {
    return 'Muitas tentativas em sequência. Aguarde alguns instantes.';
  }
  if (lower.contains('network')) {
    return 'Falha de conexão ao autenticar. Verifique sua internet.';
  }

  return message;
}

String _translatePostgrestException(PostgrestException error) {
  final msg = error.message.trim();
  final lower = msg.toLowerCase();
  final code = error.code ?? '';

  // Specific domain messages from RPCs (already in Portuguese or English equivalents)
  if (lower.contains('limite') && lower.contains('convidado')) {
    return msg.isNotEmpty
        ? msg
        : 'Você atingiu o limite de convidados permitido para esta partida.';
  }
  if (lower.contains('guest limit')) {
    return 'Você atingiu o limite de convidados permitido para esta partida.';
  }
  if (lower.contains('fechada') ||
      lower.contains('finalizada') ||
      lower.contains('lista fechada') ||
      lower.contains('closed')) {
    return 'Esta partida está fechada para novas inscrições.';
  }
  if (lower.contains('já está inscrito') ||
      lower.contains('already registered') ||
      lower.contains('duplicate') ||
      code == '23505') {
    return 'Este participante já está inscrito nesta partida.';
  }
  if (lower.contains('não encontrado') || lower.contains('not found')) {
    return msg.isNotEmpty ? msg : 'Registro não encontrado.';
  }
  if (lower.contains('inativo') || lower.contains('bloqueado')) {
    return 'Seu usuário está inativo. Procure um administrador.';
  }
  if (lower.contains('permiss') ||
      lower.contains('apenas admin') ||
      code == '42501') {
    return 'Você não tem permissão para realizar esta ação.';
  }
  if (lower.contains('vagas') && lower.contains('esgotad')) {
    return msg;
  }

  if (msg.isNotEmpty) {
    return msg;
  }
  return 'Erro ao comunicar com o servidor. Tente novamente.';
}

void showErrorSnackBar(BuildContext context, Object error) {
  if (!context.mounted) return;
  final message = translateSupabaseError(error);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

void showSuccessSnackBar(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF1B8A4B),
        behavior: SnackBarBehavior.floating,
      ),
    );
}
