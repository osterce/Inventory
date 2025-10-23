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
// logging removed for production

import '../../domain/entities/login_result.dart';

abstract class LoginRepository {
  Future<LoginResult> login(String email, String password);
  Future<LoginResult> register(String email, String password);
  Future<void> logout();
  Future<String?> getCurrentUserEmail();
  Future<Map<String, String>?> getCurrentUserInfo();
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

    // Normalize email for consistent lookup and remote calls
    final normEmail = email.trim().toLowerCase();

    // If device reports no connectivity, try local auth first
    try {
  final dynamic connRaw = await connectivity.checkConnectivity();
      final connStr = connRaw.toString().toLowerCase();
      final bool noNetwork = connStr.contains('none');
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
              final ok = await _attemptLocalAuth(normEmail, password);
              return LoginResult(success: ok, mode: ok ? AuthMode.offline : null, message: ok ? null : 'No network and local auth failed');
            }
          } else {
            // On web we cannot perform InternetAddress.lookup reliably; proceed to local auth
            final ok = await _attemptLocalAuth(normEmail, password);
            return LoginResult(success: ok, mode: ok ? AuthMode.offline : null, message: ok ? null : 'No network and local auth failed');
          }
        } catch (e) {
          // DNS check failed/timeout
            final ok = await _attemptLocalAuth(normEmail, password);
          return LoginResult(success: ok, mode: ok ? AuthMode.offline : null, message: ok ? null : 'No network and local auth failed');
        }
      }
    } catch (e) {
      // connectivity check failed; proceed to remote and fallback to local if necessary
    }

  try {
  final session = await remote.signIn(normEmail, password);
  
  // remote signIn returned session
  // received session from remote (silent)
  if (session == null) return LoginResult(success: false, message: 'No session returned from remote');
  final userId = session['user']?['id'] as String?;
      final accessToken = session['access_token'] as String?;
      if (userId != null && accessToken != null) {
        try {
          await local.cacheToken(userId, accessToken);
          // Also explicitly cache the current user id for selection
          try {
            await local.cacheCurrentUserId(userId);
          } catch (_) {}
        } catch (e) {
          // Non-fatal: failed to cache token (silenced). Intentionally ignored.
        }
        
        // After successful online login, trigger a two-way sync: push pending profiles, local -> remote, then remote -> local
        try {
          final sync = sl.get<SyncService>();
          try { developer.log('LoginRepository: starting post-login sync', name: 'login_repo'); } catch (_) {}
          await sync.pushPendingUserProfiles();
          try { developer.log('LoginRepository: pushPendingUserProfiles ok', name: 'login_repo'); } catch (_) {}
          await sync.syncLocalToRemote();
          try { developer.log('LoginRepository: syncLocalToRemote ok', name: 'login_repo'); } catch (_) {}
          await sync.syncRemoteToLocal();
          try { developer.log('LoginRepository: syncRemoteToLocal ok', name: 'login_repo'); } catch (_) {}
        } catch (e) {
          try { developer.log('LoginRepository: post-login sync failed err=${e.toString()}', name: 'login_repo'); } catch (_) {}
          // Sync failed after login; non-fatal — keep user signed in and retry later
          // Intentionally swallowing error to avoid breaking login flow.
        }
        return LoginResult(success: true, mode: AuthMode.online);
      }
  // session missing userId or accessToken
  return LoginResult(success: false, message: 'Session missing userId or accessToken');
    } catch (e) {
      // remote signIn error
      // Remote sign-in failed (possibly network). Attempt local auth as fallback.
      try {
        // attempting local auth fallback
    final localOk = await _attemptLocalAuth(normEmail, password);
        if (localOk) return LoginResult(success: true, mode: AuthMode.offline);
      } catch (e2) {
        // local auth fallback error
      }
      return LoginResult(success: false, message: e.toString());
    }
  }

  @override
  Future<LoginResult> register(String email, String password) async {
    final normEmail = email.trim().toLowerCase();
    try {
      
      // delegate to remote data source for sign up
      final res = await remote.signUp(normEmail, password);
      if (res?.user != null) {
        final userId = res!.user!.id;
        final accessToken = res.session?.accessToken;
        // persist local credentials (hashed) and cache token
        try {
          final pwHash = sha256.convert(utf8.encode(password)).toString();
          final userComp = UsersCompanion(
            id: d.Value(userId),
            email: d.Value(normEmail),
            passwordHash: d.Value(pwHash),
          );
          // insert into local DB
          await db.insertOrUpdateUser(userComp);
          // Verify insertion
          final maybe = await db.getUserByEmail(normEmail);
          if (maybe == null) {
          
            return LoginResult(success: true, mode: AuthMode.online, message: 'Registered remotely but failed to persist locally');
          }
          if (accessToken != null) await local.cacheToken(userId, accessToken);
        } catch (e) {
          // Intentionally ignoring local persistence errors for registration flow
        }
        
        return LoginResult(success: true, mode: AuthMode.online);
      }
      
      return LoginResult(success: false, message: 'Registration failed');
    } catch (e) {
      // Remote sign-in failed; returning error message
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

  @override
  Future<String?> getCurrentUserEmail() async {
    try {
      final users = await db.getAllUsers();
      if (users.isEmpty) return null;
  final email = users.first.email;
  return email.trim().toLowerCase();
    } catch (e) {
      return null;
    }
  }

  @override
  Future<Map<String, String>?> getCurrentUserInfo() async {
    try {
      // Prefer selecting the current user by cached user id (if present)
      final cid = await local.getCachedUserId();
      if (cid != null) {
        final byId = await db.getUserById(cid);
          if (byId != null) {
        final email = byId.email.trim().toLowerCase();
        final name = byId.name?.trim() ?? '';
        String roleName = '';
        if (byId.role != null && byId.role!.isNotEmpty) {
          final r = await db.getRoleById(byId.role!);
          roleName = r?.name ?? byId.role!;
        }
        // Attempt to resolve the user's branch via the user_branches mapping
        String? branchId;
        String? branchName;
        try {
          final ubs = await db.getAllUserBranches();
          for (final ub in ubs) {
            if (ub.userId == byId.id) {
              branchId = ub.branchId;
              break;
            }
          }
          if (branchId != null && branchId.isNotEmpty) {
            final branches = await db.getAllBranches();
            for (final br in branches) {
              if (br.id == branchId) {
                branchName = br.name;
                break;
              }
            }
          }
        } catch (_) {}
        return {
          'email': email,
          'role': roleName,
          'name': name,
          if (branchId != null) 'branch_id': branchId,
          if (branchName != null) 'branch': branchName,
        };
      }
      }

  final users = await db.getAllUsers();
      if (users.isEmpty) return null;
      final user = users.first;
      final email = user.email.trim().toLowerCase();
      final name = user.name?.trim() ?? '';
      String roleName = '';
      if (user.role != null && user.role!.isNotEmpty) {
        final r = await db.getRoleById(user.role!);
        roleName = r?.name ?? user.role!;
      }
      // Attempt to find branch mapping for this user
      String? branchId;
      String? branchName;
      try {
        final ubs = await db.getAllUserBranches();
        for (final ub in ubs) {
          if (ub.userId == user.id) {
            branchId = ub.branchId;
            break;
          }
        }
        if (branchId != null && branchId.isNotEmpty) {
          final branches = await db.getAllBranches();
          for (final br in branches) {
            if (br.id == branchId) {
              branchName = br.name;
              break;
            }
          }
        }
      } catch (_) {}
      return {
        'email': email,
        'role': roleName,
        'name': name,
        if (branchId != null) 'branch_id': branchId,
        if (branchName != null) 'branch': branchName,
      };
    } catch (e) {
      return null;
    }
  }
}
