import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/supabase_constants.dart';
import '../models/app_user.dart';

class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  Session? get currentSession => _client.auth.currentSession;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  Future<AppUser?> fetchCurrentUserProfile() async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) return null;

    final data = await _client
        .from(SupabaseTables.users)
        .select()
        .eq('id', authUser.id)
        .maybeSingle();

    if (data == null) return null;
    return AppUser.fromMap(data);
  }

  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = response.user;
    if (user == null) {
      throw const AuthException('Não foi possível iniciar a sessão.');
    }

    final profile = await fetchCurrentUserProfile();
    if (profile == null) {
      await _client.auth.signOut();
      throw const AuthException(
        'Perfil não encontrado na tabela de usuários. Procure um administrador.',
      );
    }

    return profile;
  }

  Future<AppUser?> signUp({
    required String nome,
    required String email,
    required String password,
    String? telefone,
  }) async {
    final response = await supabase.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'nome': nome.trim(),
        if (telefone != null && telefone.trim().isNotEmpty)
          'telefone': telefone.trim(),
        emailRedirectTo: 'rachamanager://login-callback',
      },
    );

    final user = response.user;
    if (user == null) {
      throw const AuthException('Não foi possível concluir o cadastro.');
    }

    // If email confirmation is required, session will be null until confirmed.
    if (response.session == null) {
      return null;
    }

    // Check if a DB trigger already created the `users` row; if not, create it.
    var profile = await fetchCurrentUserProfile();
    if (profile == null) {
      try {
        final inserted = await _client
            .from(SupabaseTables.users)
            .insert({
              'id': user.id,
              'nome': nome.trim(),
              'telefone': telefone?.trim().isEmpty ?? true
                  ? null
                  : telefone?.trim(),
              'role': UserRole.mensalista.value,
              'ativo': true,
            })
            .select()
            .single();
        profile = AppUser.fromMap(inserted);
      } catch (_) {
        profile = await fetchCurrentUserProfile();
      }
    }

    return profile;
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}
