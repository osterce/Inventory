import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/user.dart' as domain;

abstract class UserRemoteDataSource {
  Future<void> createUser(domain.User user);
  Future<List<domain.User>> getUsers({String? roleId, String? branchId});
  Future<void> updateUser(domain.User user);
  Future<void> deleteUser(String userId);
}

class UserRemoteDataSourceImpl implements UserRemoteDataSource {
  final SupabaseClient client;
  UserRemoteDataSourceImpl(this.client);

  @override
  Future<void> createUser(domain.User user) async {
    // TODO: implement mapping to supabase table and insert
  }

  @override
  Future<void> deleteUser(String userId) async {
    // TODO: implement
  }

  @override
  Future<List<domain.User>> getUsers({String? roleId, String? branchId}) async {
    // TODO: implement fetching from supabase
    return [];
  }

  @override
  Future<void> updateUser(domain.User user) async {
    // TODO: implement
  }
}
