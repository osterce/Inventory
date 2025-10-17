import 'package:supabase_flutter/supabase_flutter.dart';
// logging removed for production

abstract class LoginRemoteDataSource {
  Future<Map<String, dynamic>?> signIn(String email, String password);
}

class LoginRemoteDataSourceImpl implements LoginRemoteDataSource {
  final SupabaseClient client;
  LoginRemoteDataSourceImpl(this.client);

  @override
  Future<Map<String, dynamic>?> signIn(String email, String password) async {
  // Attempting signIn (silent in production)
    try {
      final res = await client.auth.signInWithPassword(
        email: email,
        password: password,
      );
  final sessionJson = res.session?.toJson();
      return sessionJson;
    } catch (e) {
      // Supabase signIn error (silenced)
      rethrow;
    }
  }
}
