import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/supabase_constants.dart';
import '../models/app_user.dart';

class AuthRepository {
  AuthRepository(this._client);

  static final _inviteCodePattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  final SupabaseClient _client;

  Session? get currentSession => _client.auth.currentSession;

  String? get pendingInviteCode {
    final value =
        _client.auth.currentUser?.userMetadata?['pending_invite_code'];
    return value is String && _inviteCodePattern.hasMatch(value) ? value : null;
  }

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

    return _syncPositionFromAuthMetadata(profile, user);
  }

  Future<AppUser?> signUp({
    required String nome,
    required String email,
    required String password,
    required FootballPosition posicao,
    String? telefone,
    String? pendingInviteCode,
  }) async {
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: 'rachamanager://login-callback',
      data: {
        'nome': nome.trim(),
        'posicao': posicao.value,
        if (telefone != null && telefone.trim().isNotEmpty)
          'telefone': telefone.trim(),
        if (pendingInviteCode != null &&
            _inviteCodePattern.hasMatch(pendingInviteCode))
          'pending_invite_code': pendingInviteCode,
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
              'telefone':
                  telefone?.trim().isEmpty ?? true ? null : telefone?.trim(),
              'posicao': posicao.value,
            })
            .select()
            .single();
        profile = AppUser.fromMap(inserted);
      } on PostgrestException {
        profile = await fetchCurrentUserProfile();
        if (profile == null) rethrow;
      }
    }

    if (profile.posicao != posicao) {
      final updated = await _client
          .from(SupabaseTables.users)
          .update({'posicao': posicao.value})
          .eq('id', user.id)
          .select()
          .single();
      profile = AppUser.fromMap(updated);
    }

    return profile;
  }

  Future<AppUser> _syncPositionFromAuthMetadata(
    AppUser profile,
    User authUser,
  ) async {
    if (profile.posicao != null) return profile;

    final rawPosition = authUser.userMetadata?['posicao'];
    if (rawPosition is! String) return profile;

    final position = FootballPosition.fromString(rawPosition);
    if (position == null) return profile;

    final updated = await _client
        .from(SupabaseTables.users)
        .update({'posicao': position.value})
        .eq('id', authUser.id)
        .select()
        .single();
    return AppUser.fromMap(updated);
  }

  Future<AppUser> updateProfile({
    required FootballPosition posicao,
    required String clubeFavorito,
    Uint8List? fotoBytes,
    String? fotoMimeType,
  }) async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) {
      throw const AuthException('Entre na sua conta para editar o perfil.');
    }

    final updates = <String, dynamic>{
      'posicao': posicao.value,
      'clube_favorito':
          clubeFavorito.trim().isEmpty ? null : clubeFavorito.trim(),
    };

    if (fotoBytes != null) {
      const bucket = SupabaseStorageBuckets.profilePhotos;
      final path = '${authUser.id}/profile';
      await _client.storage.from(bucket).uploadBinary(
            path,
            fotoBytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: fotoMimeType ?? 'image/jpeg',
            ),
          );
      updates['foto_url'] = '${_client.storage.from(bucket).getPublicUrl(path)}'
          '?v=${DateTime.now().millisecondsSinceEpoch}';
    }

    final data = await _client
        .from(SupabaseTables.users)
        .update(updates)
        .eq('id', authUser.id)
        .select()
        .single();
    return AppUser.fromMap(data);
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}
