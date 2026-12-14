import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/errors/error_translator.dart';
import '../core/utils/currency_parser.dart';
import '../core/utils/formatters.dart';
import '../models/group_payment.dart';
import '../providers/groups_provider.dart';
import '../widgets/responsive_content.dart';

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key});

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  final Set<String> _busyUsers = {};
  late DateTime _competence;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _competence = DateTime(now.year, now.month);
  }

  ({String groupId, DateTime competence}) _query(String groupId) => (
        groupId: groupId,
        competence: _competence,
      );

  Future<double?> _askMonthlyFee(
    BuildContext context,
    GroupPaymentMember member,
  ) async {
    final controller = TextEditingController(
      text: member.monthlyFee?.toStringAsFixed(2).replaceAll('.', ',') ?? '',
    );
    String? inputError;
    final amount = await showDialog<double>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Mensalidade de ${member.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Valor mensal',
                  prefixText: 'R\$ ',
                ),
              ),
              if (inputError != null) ...[
                const SizedBox(height: 8),
                Text(
                  inputError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final parsed = parseCurrencyAmount(controller.text);
                if (parsed == null) {
                  setDialogState(
                    () => inputError =
                        'Informe um valor válido, maior ou igual a zero.',
                  );
                  return;
                }
                Navigator.pop(dialogContext, parsed);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return amount;
  }

  Future<void> _setFee(
    BuildContext context,
    GroupPaymentMember member,
    String groupId,
  ) async {
    final amount = await _askMonthlyFee(context, member);
    if (amount == null || !context.mounted) return;
    await _runMemberAction(
      context,
      groupId,
      member.userId,
      () => ref.read(groupsRepositoryProvider).setMonthlyFee(
            groupId: groupId,
            userId: member.userId,
            amount: amount,
          ),
      successMessage: 'Mensalidade atualizada.',
    );
  }

  Future<void> _registerPayment(
    BuildContext context,
    GroupPaymentMember member,
    String groupId,
  ) async {
    await _runMemberAction(
      context,
      groupId,
      member.userId,
      () => ref.read(groupsRepositoryProvider).registerMonthlyPayment(
            groupId: groupId,
            userId: member.userId,
            competence: _competence,
          ),
      successMessage: 'Pagamento registrado.',
    );
  }

  Future<void> _runMemberAction(
    BuildContext context,
    String groupId,
    String userId,
    Future<void> Function() action, {
    required String successMessage,
  }) async {
    setState(() => _busyUsers.add(userId));
    try {
      await action();
      if (!mounted) return;
      ref.invalidate(groupPaymentsMembersProvider(_query(groupId)));
      ref.invalidate(overdueGroupPaymentsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMessage)),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(translateSupabaseError(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyUsers.remove(userId));
    }
  }

  void _changeMonth(int offset) {
    setState(() {
      _competence = DateTime(_competence.year, _competence.month + offset);
    });
  }

  @override
  Widget build(BuildContext context) {
    final group = ref.watch(currentGroupProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Financeiro')),
      body: ResponsiveContent(
        child: group == null
            ? const Center(child: Text('Selecione um grupo para continuar.'))
            : !group.isAdmin
                ? const Center(
                    child: Text(
                        'Somente administradores podem gerenciar pagamentos.'),
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'Mês anterior',
                              onPressed: () => _changeMonth(-1),
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Expanded(
                              child: Text(
                                DateFormat.yMMMM('pt_BR').format(_competence),
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Próximo mês',
                              onPressed: _isCurrentMonth
                                  ? null
                                  : () => _changeMonth(1),
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'Vencimento todo dia 10. Defina o valor de cada '
                          'mensalista e registre os pagamentos recebidos.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ref
                            .watch(
                                groupPaymentsMembersProvider(_query(group.id)))
                            .when(
                              loading: () => const Center(
                                child: CircularProgressIndicator(),
                              ),
                              error: (error, _) => Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(translateSupabaseError(error)),
                                ),
                              ),
                              data: (members) => members.isEmpty
                                  ? const Center(
                                      child: Text(
                                        'Não há mensalistas neste grupo.',
                                      ),
                                    )
                                  : ListView.separated(
                                      padding: const EdgeInsets.all(12),
                                      itemCount: members.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(height: 8),
                                      itemBuilder: (context, index) {
                                        final member = members[index];
                                        return _PaymentMemberCard(
                                          member: member,
                                          competence: _competence,
                                          busy: _busyUsers
                                              .contains(member.userId),
                                          onSetFee: () => _setFee(
                                            context,
                                            member,
                                            group.id,
                                          ),
                                          onRegisterPayment:
                                              member.monthlyFee == null ||
                                                      member.monthlyFee! <= 0 ||
                                                      member.hasPaid ||
                                                      _busyUsers.contains(
                                                        member.userId,
                                                      )
                                                  ? null
                                                  : () => _registerPayment(
                                                        context,
                                                        member,
                                                        group.id,
                                                      ),
                                        );
                                      },
                                    ),
                            ),
                      ),
                    ],
                  ),
      ),
    );
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _competence.year == now.year && _competence.month == now.month;
  }
}

class _PaymentMemberCard extends StatelessWidget {
  const _PaymentMemberCard({
    required this.member,
    required this.competence,
    required this.busy,
    required this.onSetFee,
    required this.onRegisterPayment,
  });

  final GroupPaymentMember member;
  final DateTime competence;
  final bool busy;
  final VoidCallback onSetFee;
  final VoidCallback? onRegisterPayment;

  @override
  Widget build(BuildContext context) {
    final fee = member.monthlyFee;
    final status = member.hasPaid
        ? 'Pago: ${AppFormatters.formatValor(member.paidAmount ?? fee ?? 0)}'
        : fee == null
            ? 'Defina a mensalidade'
            : fee == 0
                ? 'Sem cobrança'
                : 'Pagamento não registrado';

    return Card(
      child: ListTile(
        title: Text(member.name),
        subtitle: Text(
          'Mensalidade: ${fee == null ? 'não definida' : AppFormatters.formatValor(fee)}'
          '\n${DateFormat.yMMMM('pt_BR').format(competence)}: $status',
        ),
        isThreeLine: true,
        trailing: busy
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : PopupMenuButton<String>(
                tooltip: 'Ações financeiras',
                onSelected: (action) {
                  if (action == 'fee') onSetFee();
                  if (action == 'payment') onRegisterPayment?.call();
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'fee',
                    child: Text('Definir mensalidade'),
                  ),
                  PopupMenuItem(
                    value: 'payment',
                    enabled: onRegisterPayment != null,
                    child: const Text('Registrar pagamento'),
                  ),
                ],
              ),
      ),
    );
  }
}
