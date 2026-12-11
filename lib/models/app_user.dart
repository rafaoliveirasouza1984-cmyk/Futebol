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

enum FootballPosition {
  goleiro('goleiro', 'Goleiro'),
  lateral('lateral', 'Lateral'),
  zagueiro('zagueiro', 'Zagueiro'),
  meia('meia', 'Meia'),
  atacante('atacante', 'Atacante');

  const FootballPosition(this.value, this.label);

  final String value;
  final String label;

  static FootballPosition? fromString(String? raw) {
    for (final position in FootballPosition.values) {
      if (position.value == raw) return position;
    }
    return null;
  }
}

class AppUser {
  const AppUser({
    required this.id,
    required this.nome,
    this.telefone,
    this.fotoUrl,
    this.posicao,
    this.clubeFavorito,
    required this.role,
    required this.ativo,
  });

  final String id;
  final String nome;
  final String? telefone;
  final String? fotoUrl;
  final FootballPosition? posicao;
  final String? clubeFavorito;
  final UserRole role;
  final bool ativo;

  bool get isAdmin => role == UserRole.admin;

  factory AppUser.fromMap(Map<String, dynamic> map) {
    return AppUser(
      id: map['id'].toString(),
      nome: (map['nome'] as String?) ?? '',
      telefone: map['telefone'] as String?,
      fotoUrl: map['foto_url'] as String?,
      posicao: FootballPosition.fromString(map['posicao'] as String?),
      clubeFavorito: map['clube_favorito'] as String?,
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
      'posicao': posicao?.value,
      'clube_favorito': clubeFavorito,
      'role': role.value,
      'ativo': ativo,
    };
  }
}
