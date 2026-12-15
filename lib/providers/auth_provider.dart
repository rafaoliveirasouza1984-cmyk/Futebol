import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';
import '../repositories/auth_repository.dart';
import '../services/push_notifications_service.dart';
import 'supabase_provider.dart';

enum AuthStatus {
  initializing,
  unauthenticated,
  blocked,
  authenticated,
}

class AppAuthState {
  const AppAuthState({
    required this.status,
    this.user,
    this.errorMessage,
    this.pendingInviteCode,
  });

  const AppAuthState.initializing()
      : status = AuthStatus.initializing,
        user = null,
        errorMessage = null,
        pendingInviteCode = null;

  const AppAuthState.unauthenticated([this.errorMessage])
      : status = AuthStatus.unauthenticated,
        user = null,
        pendingInviteCode = null;

  const AppAuthState.blocked(this.user)
      : status = AuthStatus.blocked,
        errorMessage = null,
        pendingInviteCode = null;

  const AppAuthState.authenticated(
    this.user, {
    this.pendingInviteCode,
  })  : status = AuthStatus.authenticated,
        errorMessage = null;

  final AuthStatus status;
  final AppUser? user;
  final String? errorMessage;
  final String? pendingInviteCode;

  bool get isAdmin => user?.isAdmin ?? false;
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(supabaseClientProvider));
});

class AuthController extends Notifier<AppAuthState> {
  StreamSubscription<AuthState>? _authSubscription;

  @override
  AppAuthState build() {
    final repo = ref.watch(authRepositoryProvider);

    _authSubscription?.cancel();
    _authSubscription = repo.authStateChanges.listen((event) {
      if (event.event == AuthChangeEvent.signedOut) {
        state = const AppAuthState.unauthenticated();
      } else if (event.event == AuthChangeEvent.signedIn ||
          event.event == AuthChangeEvent.tokenRefreshed ||
          event.event == AuthChangeEvent.userUpdated) {
        loadSessionProfile();
      }
    });

    ref.onDispose(() {
      _authSubscription?.cancel();
    });

    Future.microtask(loadSessionProfile);
    return const AppAuthState.initializing();
  }

  Future<void> loadSessionProfile() async {
    final repo = ref.read(authRepositoryProvider);
    final session = repo.currentSession;

    if (session == null) {
      state = const AppAuthState.unauthenticated();
      return;
    }

    try {
      final profile = await repo.fetchCurrentUserProfile();
      if (profile == null) {
        await repo.signOut();
        state = const AppAuthState.unauthenticated(
          'Perfil não encontrado. Contate um administrador.',
        );
        return;
      }

      if (!profile.ativo) {
        state = AppAuthState.blocked(profile);
        return;
      }

      state = AppAuthState.authenticated(
        profile,
        pendingInviteCode: repo.pendingInviteCode,
      );
    } catch (e) {
      state = AppAuthState.unauthenticated(e.toString());
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final profile = await repo.signIn(email: email, password: password);

    if (!profile.ativo) {
      state = AppAuthState.blocked(profile);
      return;
    }

    state = AppAuthState.authenticated(
      profile,
      pendingInviteCode: repo.pendingInviteCode,
    );
  }

  /// Returns `true` if immediately signed in, or `false` if email confirmation is required.
  Future<bool> signUp({
    required String nome,
    required String email,
    required String password,
    required FootballPosition posicao,
    String? telefone,
    String? pendingInviteCode,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final profile = await repo.signUp(
      nome: nome,
      email: email,
      password: password,
      posicao: posicao,
      telefone: telefone,
      pendingInviteCode: pendingInviteCode,
    );

    if (profile == null) {
      return false;
    }

    if (!profile.ativo) {
      state = AppAuthState.blocked(profile);
    } else {
      state = AppAuthState.authenticated(
        profile,
        pendingInviteCode: pendingInviteCode,
      );
    }
    return true;
  }

  Future<void> updateProfile({
    required FootballPosition posicao,
    required String clubeFavorito,
    Uint8List? fotoBytes,
    String? fotoMimeType,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final profile = await repo.updateProfile(
      posicao: posicao,
      clubeFavorito: clubeFavorito,
      fotoBytes: fotoBytes,
      fotoMimeType: fotoMimeType,
    );

    state = profile.ativo
        ? AppAuthState.authenticated(
            profile,
            pendingInviteCode: repo.pendingInviteCode,
          )
        : AppAuthState.blocked(profile);
  }

  void clearPendingInviteCode() {
    final user = state.user;
    if (state.status != AuthStatus.authenticated || user == null) return;
    state = AppAuthState.authenticated(user);
  }

  Future<void> signOut() async {
    final repo = ref.read(authRepositoryProvider);
    final userId = state.user?.id;
    if (userId != null) {
      await PushNotificationsService.unregisterDevice(userId);
    }
    await repo.signOut();
    state = const AppAuthState.unauthenticated();
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AppAuthState>(AuthController.new);

final currentUserProvider = Provider<AppUser?>((ref) {
  return ref.watch(authControllerProvider).user;
});

/// Listenable bridge so GoRouter refreshes whenever [authControllerProvider] changes.
class RouterRefreshNotifier extends ChangeNotifier {
  RouterRefreshNotifier(Ref ref) {
    ref.listen<AppAuthState>(authControllerProvider, (_, __) {
      notifyListeners();
    });
  }
}

final routerRefreshNotifierProvider = Provider<RouterRefreshNotifier>((ref) {
  final notifier = RouterRefreshNotifier(ref);
  ref.onDispose(notifier.dispose);
  return notifier;
});
