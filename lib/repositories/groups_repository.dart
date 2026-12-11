import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/supabase_constants.dart';
import '../models/football_group.dart';

class GroupsRepository {
  GroupsRepository(this._client);

  final SupabaseClient _client;

  Future<List<FootballGroup>> fetchMyGroups() async {
    final rows = await _client.rpc(SupabaseRpcs.gruposListarMeus);
    return _rows(rows).map(FootballGroup.fromMap).toList();
  }

  Future<List<GroupMember>> fetchMembers(String groupId) async {
    final rows = await _client.rpc(
      SupabaseRpcs.gruposListarMembros,
      params: {SupabaseRpcParams.grupoId: groupId},
    );
    return _rows(rows).map(GroupMember.fromMap).toList();
  }

  Future<List<MonthlyMemberSearchResult>> searchMonthlyMembers({
    required String groupId,
    required String query,
  }) async {
    final rows = await _client.rpc(
      SupabaseRpcs.gruposBuscarMensalistas,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.busca: query.trim(),
      },
    );
    return _rows(rows).map(MonthlyMemberSearchResult.fromMap).toList();
  }

  Future<String> createGroup(String name) async {
    final result = await _client.rpc(
      SupabaseRpcs.gruposCriar,
      params: {SupabaseRpcParams.nome: name.trim()},
    );
    if (result is! String) {
      throw const FormatException('Resposta inesperada ao criar o grupo.');
    }
    return result;
  }

  Future<void> addMonthlyMember({
    required String groupId,
    required String userId,
    required bool isAdmin,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposAdicionarMensalista,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.usuarioId: userId,
        SupabaseRpcParams.administrador: isAdmin,
      },
    );
  }

  Future<String> createInvite(String groupId) async {
    final result = await _client.rpc(
      SupabaseRpcs.gruposCriarConvite,
      params: {SupabaseRpcParams.grupoId: groupId},
    );
    if (result is! String) {
      throw const FormatException('Resposta inesperada ao gerar convite.');
    }
    return result;
  }

  Future<String> joinWithInvite(String code) async {
    final rows = await _client.rpc(
      SupabaseRpcs.gruposEntrarPorConvite,
      params: {SupabaseRpcParams.codigo: code},
    );
    final result = _rows(rows);
    if (result.length != 1 || result.first['grupo_id'] == null) {
      throw const FormatException('Resposta inesperada ao entrar no grupo.');
    }
    return result.first['grupo_id'].toString();
  }

  Future<void> setGroupAdmin({
    required String groupId,
    required String userId,
    required bool isAdmin,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposDefinirAdministrador,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.usuarioId: userId,
        SupabaseRpcParams.administrador: isAdmin,
      },
    );
  }

  Future<void> removeMember({
    required String groupId,
    required String userId,
  }) async {
    await _client.rpc(
      SupabaseRpcs.gruposRemoverMembro,
      params: {
        SupabaseRpcParams.grupoId: groupId,
        SupabaseRpcParams.usuarioId: userId,
      },
    );
  }

  List<Map<String, dynamic>> _rows(dynamic result) {
    if (result is! List) {
      throw const FormatException('Resposta inesperada do Supabase.');
    }
    return result.cast<Map<String, dynamic>>();
  }
}
