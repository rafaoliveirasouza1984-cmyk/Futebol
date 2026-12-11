class FootballGroup {
  const FootballGroup({
    required this.id,
    required this.name,
    required this.isAdmin,
    required this.isMensalista,
  });

  final String id;
  final String name;
  final bool isAdmin;
  final bool isMensalista;

  factory FootballGroup.fromMap(Map<String, dynamic> map) {
    return FootballGroup(
      id: map['grupo_id'].toString(),
      name: (map['nome'] as String?) ?? '',
      isAdmin: (map['administrador'] as bool?) ?? false,
      isMensalista: (map['mensalista'] as bool?) ?? false,
    );
  }
}

class GroupMember {
  const GroupMember({
    required this.userId,
    required this.name,
    required this.isMensalista,
    required this.isAdmin,
  });

  final String userId;
  final String name;
  final bool isMensalista;
  final bool isAdmin;

  factory GroupMember.fromMap(Map<String, dynamic> map) {
    return GroupMember(
      userId: map['usuario_id'].toString(),
      name: (map['nome'] as String?) ?? '',
      isMensalista: (map['mensalista'] as bool?) ?? false,
      isAdmin: (map['administrador'] as bool?) ?? false,
    );
  }
}

class MonthlyMemberSearchResult {
  const MonthlyMemberSearchResult({
    required this.userId,
    required this.name,
    this.phone,
  });

  final String userId;
  final String name;
  final String? phone;

  factory MonthlyMemberSearchResult.fromMap(Map<String, dynamic> map) {
    return MonthlyMemberSearchResult(
      userId: map['usuario_id'].toString(),
      name: (map['nome'] as String?) ?? '',
      phone: map['telefone'] as String?,
    );
  }
}
