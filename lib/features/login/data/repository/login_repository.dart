import '../datasources/login_remote_data_source.dart';
import '../datasources/login_local_data_source.dart';
// logging removed for production
import 'package:connectivity_plus/connectivity_plus.dart';
import '../../../../core/data/local/app_database.dart';
import '../../../../di.dart';
import '../../../../core/data/sync/sync_service.dart';
// logging removed for production
import 'package:flutter/foundation.dart';
import 'dart:io' show InternetAddress;
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:drift/drift.dart' as d;
import 'dart:developer' as developer;

import '../../domain/entities/login_result.dart';

abstract class LoginRepository {
  Future<LoginResult> login(String email, String password);
  Future<LoginResult> register(String email, String password);
  Future<void> logout();
}

class LoginRepositoryImpl implements LoginRepository {
  final LoginRemoteDataSource remote;
  final LoginLocalDataSource local;
  final AppDatabase db;
  final Connectivity connectivity;

  LoginRepositoryImpl({required this.remote, required this.local, required this.db, required this.connectivity});

  @override
  Future<LoginResult> login(String email, String password) async {
  // silent login attempt

    // If device reports no connectivity, try local auth first
    try {
  final dynamic connRaw = await connectivity.checkConnectivity();
      final bool noNetwork;
      if (connRaw is ConnectivityResult) {
        noNetwork = connRaw == ConnectivityResult.none;
      } else if (connRaw is List<ConnectivityResult>) {
        noNetwork = connRaw.contains(ConnectivityResult.none) || connRaw.isEmpty;
      } else {
        noNetwork = false;
      }
  // connectivity interpreted
      if (noNetwork) {
        // connectivity plugin reports no network. Double-check with a quick DNS lookup (non-web).
        try {
          if (!kIsWeb) {
            // performing DNS lookup to verify connectivity
            final result = await InternetAddress.lookup('example.com').timeout(const Duration(seconds: 3));
            if (result.isNotEmpty) {
              // We have DNS resolution -> consider network available
              // override
              // continue with remote sign-in
            } else {
              // No DNS -> proceed to local auth
              final ok = await _attemptLocalAuth(email, password);
              return LoginResult(success: ok, mode: ok ? AuthMode.offline : null, message: ok ? null : 'No network and local auth failed');
            }
          } else {
            // On web we cannot perform InternetAddress.lookup reliably; proceed to local auth
            final ok = await _attemptLocalAuth(email, password);
            return LoginResult(success: ok, mode: ok ? AuthMode.offline : null, message: ok ? null : 'No network and local auth failed');
          }
        } catch (e) {
          // DNS check failed/timeout
          final ok = await _attemptLocalAuth(email, password);
          return LoginResult(success: ok, mode: ok ? AuthMode.offline : null, message: ok ? null : 'No network and local auth failed');
        }
      }
    } catch (e) {
      // connectivity check failed; proceed to remote and fallback to local if necessary
    }

    try {
    final session = await remote.signIn(email, password);
  // remote signIn returned session
  // received session from remote (silent)
  if (session == null) return LoginResult(success: false, message: 'No session returned from remote');
      final userId = session['user']?['id'] as String?;
      final accessToken = session['access_token'] as String?;
      if (userId != null && accessToken != null) {
        try {
          await local.cacheToken(userId, accessToken);
        } catch (e) {
          // Non-fatal: failed to cache token (silenced)
        }
        // After successful online login, trigger a two-way sync: local -> remote, then remote -> local
        try {
          final sync = sl.get<SyncService>();
          await sync.syncLocalToRemote();
          await sync.syncRemoteToLocal();
        } catch (_) {}
        return LoginResult(success: true, mode: AuthMode.online);
      }
  // session missing userId or accessToken
  return LoginResult(success: false, message: 'Session missing userId or accessToken');
    } catch (e) {
      // remote signIn error
      // error during remote.signIn (silenced)
      // Remote sign-in failed (possibly network). Attempt local auth as fallback.
      try {
        // attempting local auth fallback
        final localOk = await _attemptLocalAuth(email, password);
        if (localOk) return LoginResult(success: true, mode: AuthMode.offline);
      } catch (e2) {
        // local auth fallback error
        // local auth fallback failed (silenced)
      }
      return LoginResult(success: false, message: e.toString());
    }
  }

  @override
  Future<LoginResult> register(String email, String password) async {
    try {
      if (kDebugMode) developer.log('Calling remote.signUp for $email', name: 'LoginRepository');
      // delegate to remote data source for sign up
      final res = await remote.signUp(email, password);
      if (res?.user != null) {
        final userId = res!.user!.id;
        final accessToken = res.session?.accessToken;
        // persist local credentials (hashed) and cache token
        try {
          final pwHash = sha256.convert(utf8.encode(password)).toString();
          final userComp = UsersCompanion(
            id: d.Value(userId),
            email: d.Value(email),
            passwordHash: d.Value(pwHash),
          );
          // insert into local DB
          await db.insertOrUpdateUser(userComp);
          if (accessToken != null) await local.cacheToken(userId, accessToken);
        } catch (e) {
          if (kDebugMode) developer.log('Local persist error: $e', name: 'LoginRepository');
        }
        if (kDebugMode) developer.log('Registration succeeded for $email (userId=$userId)', name: 'LoginRepository');
        return LoginResult(success: true, mode: AuthMode.online);
      }
      if (kDebugMode) developer.log('Registration response missing user object for $email', name: 'LoginRepository');
      return LoginResult(success: false, message: 'Registration failed');
    } catch (e) {
      if (kDebugMode) developer.log('Remote signUp error: $e', name: 'LoginRepository');
      return LoginResult(success: false, message: e.toString());
    }
  }

  Future<bool> _attemptLocalAuth(String email, String password) async {
    try {
      final user = await db.getUserByEmail(email);
      if (user == null) return false;
      if (user.passwordHash == null) return false;
      final pwHash = sha256.convert(utf8.encode(password)).toString();
      if (pwHash == user.passwordHash) {
        // Optionally cache a marker token to indicate an offline session
        try {
          await local.cacheToken(user.id, 'offline:${DateTime.now().millisecondsSinceEpoch}');
        } catch (e) {
          // failed to cache offline token (silenced)
        }
        return true;
      }
  return false;
    } catch (e) {
      return false;
    }
  }

  @override
  Future<void> logout() async {
    try {
      await remote.signOut();
    } catch (e) {
      // remote signOut failed; proceed to clear local token anyway
    }

    try {
      await local.clearToken();
    } catch (e) {
      // error clearing token (silenced)
    }
  }
}
