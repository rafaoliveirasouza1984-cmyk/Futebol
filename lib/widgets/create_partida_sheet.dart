import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/error_translator.dart';
import '../core/utils/formatters.dart';
import '../providers/groups_provider.dart';
import '../providers/partidas_provider.dart';

Future<void> showCreatePartidaSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => const CreatePartidaSheet(),
  );
}

class CreatePartidaSheet extends ConsumerStatefulWidget {
  const CreatePartidaSheet({super.key});

  @override
  ConsumerState<CreatePartidaSheet> createState() => _CreatePartidaSheetState();
}

class _CreatePartidaSheetState extends ConsumerState<CreatePartidaSheet> {
  final _formKey = GlobalKey<FormState>();
  final _localController = TextEditingController();
  final _valorController = TextEditingController(text: '25,00');
  final _vagasController = TextEditingController(text: '14');
  final _convidadosController = TextEditingController(text: '2');

  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    _selectedDate = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    _selectedTime = const TimeOfDay(hour: 20, minute: 0);
  }

  @override
  void dispose() {
    _localController.dispose();
    _valorController.dispose();
    _vagasController.dispose();
    _convidadosController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  double? _parseValor(String raw) {
    final normalized = raw.trim().replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final group = ref.read(currentGroupProvider);
    if (group == null) {
      showErrorSnackBar(context, Exception('Nenhum grupo está selecionado.'));
      return;
    }

    final dataHora = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    final valor = _parseValor(_valorController.text) ?? 0;
    final vagas = int.parse(_vagasController.text.trim());
    final limiteConvidados = int.parse(_convidadosController.text.trim());

    setState(() => _isSaving = true);
    try {
      await ref.read(partidasRepositoryProvider).criarPartida(
            groupId: group.id,
            dataHora: dataHora,
            local: _localController.text,
            valorAvulso: valor,
            limiteVagas: vagas,
            limiteConvidadosPorMensalista: limiteConvidados,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      showSuccessSnackBar(context, 'Partida criada com sucesso!');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final combinedPreview = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 24),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    'Nova Partida',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _localController,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Local da partida',
                      hintText: 'Ex: Arena Society Centro',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().length < 2) {
                        return 'Informe o local da partida.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSaving ? null : _pickDate,
                          icon: const Icon(Icons.calendar_today_outlined,
                              size: 18),
                          label:
                              Text(AppFormatters.formatData(combinedPreview)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSaving ? null : _pickTime,
                          icon:
                              const Icon(Icons.access_time_outlined, size: 18),
                          label:
                              Text(AppFormatters.formatHora(combinedPreview)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _valorController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Valor avulso (R\$)',
                      prefixIcon: Icon(Icons.attach_money),
                    ),
                    validator: (value) {
                      final parsed = _parseValor(value ?? '');
                      if (parsed == null || parsed < 0) {
                        return 'Informe um valor válido.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _vagasController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Limite de vagas',
                            prefixIcon: Icon(Icons.groups_outlined),
                          ),
                          validator: (value) {
                            final parsed = int.tryParse(value?.trim() ?? '');
                            if (parsed == null || parsed <= 0) {
                              return 'Mínimo 1';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _convidadosController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: 'Convidados/mens.',
                            prefixIcon: Icon(Icons.person_add_alt_1_outlined),
                          ),
                          validator: (value) {
                            final parsed = int.tryParse(value?.trim() ?? '');
                            if (parsed == null || parsed < 0) {
                              return 'Mínimo 0';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  ElevatedButton(
                    onPressed: _isSaving ? null : _submit,
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Criar Partida'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
