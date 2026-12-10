enum UserRole {
  admin('admin'),
  mensalista('mensalista');

  const UserRole(this.value);
  final String value;

  static UserRole fromString(String? raw) {
    return UserRole.values.firstWhere(
      (role) => role.value == raw,
      orElse: () => UserRole.mensalista,
    );
  }
}

class AppUser {
  const AppUser({
    required this.id,
    required this.nome,
    this.telefone,
    this.fotoUrl,
    required this.role,
    required this.ativo,
  });

  final String id;
  final String nome;
  final String? telefone;
  final String? fotoUrl;
  final UserRole role;
  final bool ativo;

  bool get isAdmin => role == UserRole.admin;

  factory AppUser.fromMap(Map<String, dynamic> map) {
    return AppUser(
      id: map['id'].toString(),
      nome: (map['nome'] as String?) ?? '',
      telefone: map['telefone'] as String?,
      fotoUrl: map['foto_url'] as String?,
      role: UserRole.fromString(map['role'] as String?),
      ativo: (map['ativo'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nome': nome,
      'telefone': telefone,
      'foto_url': fotoUrl,
      'role': role.value,
      'ativo': ativo,
    };
  }
}
