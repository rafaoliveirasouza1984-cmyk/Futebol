import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/errors/error_translator.dart';
import '../core/router/app_router.dart';
import '../providers/auth_provider.dart';
import '../providers/groups_provider.dart';
import '../providers/partidas_provider.dart';

class JoinGroupScreen extends ConsumerStatefulWidget {
  const JoinGroupScreen({super.key, this.initialCode});

  final String? initialCode;

  @override
  ConsumerState<JoinGroupScreen> createState() => _JoinGroupScreenState();
}

class _JoinGroupScreenState extends ConsumerState<JoinGroupScreen> {
  late final TextEditingController _codeController;
  var _joining = false;
  var _autoJoinScheduled = false;
  String? _errorMessage;

  static final _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController(text: widget.initialCode ?? '');
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _joinGroup() async {
    final code = _codeController.text.trim();
    if (!_uuidPattern.hasMatch(code)) {
      setState(() => _errorMessage = 'Informe um código de convite válido.');
      return;
    }

    setState(() {
      _joining = true;
      _errorMessage = null;
    });
    try {
      final groupId =
          await ref.read(groupsRepositoryProvider).joinWithInvite(code);
      ref.read(authControllerProvider.notifier).clearPendingInviteCode();
      ref.read(selectedGroupIdProvider.notifier).state = groupId;
      ref.invalidate(userGroupsProvider);
      ref.invalidate(partidasStreamProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Você entrou no grupo como mensalista.')),
      );
      context.go(AppRoutes.home);
    } catch (error) {
      if (mounted) {
        setState(() {
          _joining = false;
          _errorMessage = translateSupabaseError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    if (widget.initialCode != null &&
        authState.status == AuthStatus.authenticated &&
        !_autoJoinScheduled) {
      _autoJoinScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _joinGroup();
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Entrar em um grupo')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.groups_outlined, size: 56),
                const SizedBox(height: 16),
                const Text(
                  'Insira o código de convite enviado pelo administrador. '
                  'Você será adicionado como mensalista.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _codeController,
                  enabled: !_joining,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Código de convite',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _joining ? null : _joinGroup,
                  icon: _joining
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.login),
                  label: Text(_joining ? 'Entrando...' : 'Entrar no grupo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
