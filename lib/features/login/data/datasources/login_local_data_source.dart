import '../../../../core/data/local/app_database.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// logging removed for production

abstract class LoginLocalDataSource {
  Future<void> cacheToken(String userId, String accessToken);
  Future<String?> getCachedToken();
  Future<void> clearToken();
}

class LoginLocalDataSourceImpl implements LoginLocalDataSource {
  final AppDatabase db;
  final FlutterSecureStorage secureStorage;
  static const _tokenKey = 'auth_access_token';

  LoginLocalDataSourceImpl(this.db, this.secureStorage);

  @override
  Future<void> cacheToken(String userId, String accessToken) async {
    try {
      await secureStorage.write(key: _tokenKey, value: accessToken);
    } catch (e) {
      // fallback to app database
      await db.insertOrUpdateToken(_tokenKey, accessToken);
    }
  }

  @override
  Future<String?> getCachedToken() async {
    try {
      final tok = await secureStorage.read(key: _tokenKey);
      if (tok != null) return tok;
    } catch (e) {
      // try DB fallback
    }

    // Fallback to DB
    final dbToken = await db.getToken(_tokenKey);
  return dbToken;
  }

  @override
  Future<void> clearToken() async {
    try {
      await secureStorage.delete(key: _tokenKey);
    } catch (e) {
      await db.clearToken(_tokenKey);
    }
  }
}
