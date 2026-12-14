class GroupPaymentMember {
  const GroupPaymentMember({
    required this.userId,
    required this.name,
    required this.hasPaid,
    this.monthlyFee,
    this.paidAmount,
    this.paidAt,
  });

  final String userId;
  final String name;
  final double? monthlyFee;
  final bool hasPaid;
  final double? paidAmount;
  final DateTime? paidAt;

  factory GroupPaymentMember.fromMap(Map<String, dynamic> map) {
    return GroupPaymentMember(
      userId: map['usuario_id'].toString(),
      name: (map['nome'] as String?) ?? '',
      monthlyFee: _asDouble(map['valor_mensal']),
      hasPaid: (map['pago_competencia'] as bool?) ?? false,
      paidAmount: _asDouble(map['valor_pago']),
      paidAt: DateTime.tryParse(map['pago_em']?.toString() ?? ''),
    );
  }
}

class OverdueGroupPayment {
  const OverdueGroupPayment({
    required this.groupId,
    required this.groupName,
    required this.competence,
    required this.dueDate,
    required this.amount,
  });

  final String groupId;
  final String groupName;
  final DateTime competence;
  final DateTime dueDate;
  final double amount;

  factory OverdueGroupPayment.fromMap(Map<String, dynamic> map) {
    return OverdueGroupPayment(
      groupId: map['grupo_id'].toString(),
      groupName: (map['grupo_nome'] as String?) ?? '',
      competence: DateTime.parse(map['competencia'].toString()),
      dueDate: DateTime.parse(map['vence_em'].toString()),
      amount: _asDouble(map['valor_mensal']) ?? 0,
    );
  }
}

double? _asDouble(dynamic value) {
  if (value == null) return null;
  return double.tryParse(value.toString());
}
