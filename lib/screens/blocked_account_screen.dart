import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/error_translator.dart';
import '../providers/auth_provider.dart';

class BlockedAccountScreen extends ConsumerStatefulWidget {
  const BlockedAccountScreen({super.key});

  @override
  ConsumerState<BlockedAccountScreen> createState() =>
      _BlockedAccountScreenState();
}

class _BlockedAccountScreenState extends ConsumerState<BlockedAccountScreen> {
  bool _isChecking = false;

  Future<void> _recheckStatus() async {
    setState(() => _isChecking = true);
    try {
      await ref.read(authControllerProvider.notifier).loadSessionProfile();
      if (!mounted) return;
      final status = ref.read(authControllerProvider).status;
      if (status == AuthStatus.blocked) {
        showErrorSnackBar(
          context,
          'Sua conta continua inativa. Procure um administrador.',
        );
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.errorContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.block_rounded,
                          size: 44,
                          color: theme.colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Acesso Bloqueado',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Olá${user != null && user.nome.isNotEmpty ? ', ${user.nome}' : ''}. '
                        'Seu cadastro está inativo no momento e não possui permissão para acessar as partidas.\n\n'
                        'Entre em contato com um administrador do racha para liberar seu acesso.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _isChecking ? null : _recheckStatus,
                          icon: _isChecking
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.refresh),
                          label: const Text('Verificar novamente'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isChecking
                              ? null
                              : () => ref
                                  .read(authControllerProvider.notifier)
                                  .signOut(),
                          icon: const Icon(Icons.logout),
                          label: const Text('Sair da conta'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
