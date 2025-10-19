import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/branch.dart' as domain;

abstract class BranchRemoteDataSource {
  Future<void> createBranch(domain.Branch branch);
  Future<void> updateBranch(domain.Branch branch);
  Future<void> deleteBranch(String id);
  Future<List<domain.Branch>> fetchAllBranches();
}

class BranchRemoteDataSourceImpl implements BranchRemoteDataSource {
  final SupabaseClient client;
  BranchRemoteDataSourceImpl(this.client);

  String _tableName() => const String.fromEnvironment('SUPABASE_BRANCHES_TABLE', defaultValue: 'branches');

  @override
  Future<void> createBranch(domain.Branch branch) async {
    await client.from(_tableName()).insert({
      'id': branch.id,
      'name': branch.name,
      'address': branch.address,
      'city': branch.city,
      'is_active': branch.isActive,
      'created_at': branch.createdAt?.toIso8601String(),
      'updated_at': branch.updatedAt?.toIso8601String(),
    });
  }

  @override
  Future<void> deleteBranch(String id) async {
    await client.from(_tableName()).delete().eq('id', id);
  }

  @override
  Future<List<domain.Branch>> fetchAllBranches() async {
    final res = await client.from(_tableName()).select();
    final dynamic data = res;
    if (data is! List) return [];
    return data.map<domain.Branch>((item) {
      return domain.Branch(
        id: item['id'] as String,
        name: (item['name'] as String?) ?? '',
        address: (item['address'] as String?) ?? '',
        city: (item['city'] as String?) ?? '',
        isActive: item.containsKey('is_active') ? (item['is_active'] as bool) : true,
        createdAt: item['created_at'] != null ? DateTime.tryParse(item['created_at'] as String) : null,
        updatedAt: item['updated_at'] != null ? DateTime.tryParse(item['updated_at'] as String) : null,
      );
    }).toList();
  }

  @override
  Future<void> updateBranch(domain.Branch branch) async {
    await client.from(_tableName()).update({
      'name': branch.name,
      'address': branch.address,
      'city': branch.city,
      'is_active': branch.isActive,
      'updated_at': branch.updatedAt?.toIso8601String(),
    }).eq('id', branch.id);
  }
}
