import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory/core/utils/app_logger.dart';
import '../../domain/entities/user.dart' as domain;
import 'dart:math';
import 'dart:convert';

abstract class UserRemoteDataSource {
  /// Returns true if the remote profile row was inserted. Returns false if
  /// signUp succeeded but no session was available and the insert was skipped.
  Future<bool> createUser(domain.User user, {String? password});
  Future<List<domain.User>> getUsers({String? roleId, String? branchId});
  Future<bool> updateUser(domain.User user);
  Future<void> deleteUser(String userId);
}

class UserRemoteDataSourceImpl implements UserRemoteDataSource {
  final SupabaseClient client;
  UserRemoteDataSourceImpl(this.client);

  @override
  Future<bool> createUser(domain.User user, {String? password}) async {
    try {
      // Use provided password if available; otherwise generate a temporary random password.
      final pwdToUse = password ?? (() {
        final rnd = Random.secure();
        final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
        return base64Url.encode(bytes);
      })();

      // Attempt to sign up the user via Supabase auth using the chosen password
      AppLogger.d('UserRemoteDataSource.createUser: attempting signUp for email=${user.email}', name: 'UserRemoteDataSource');
      final signUpRes = await client.auth.signUp(email: user.email.trim().toLowerCase(), password: pwdToUse);
      final newUserId = signUpRes.user?.id;
      AppLogger.d('UserRemoteDataSource.createUser: signUp.userId=$newUserId sessionPresent=${signUpRes.session != null}', name: 'UserRemoteDataSource');

      // If signUp didn't return a user id, throw to let caller handle
      if (newUserId == null) {
        AppLogger.d('UserRemoteDataSource.createUser: signUp returned no user id for email=${user.email}', name: 'UserRemoteDataSource');
        throw Exception('Failed to create auth user');
      }

      // If signUp didn't return a session (common when email confirmation is required),
      // the client is NOT authenticated yet and attempts to insert will be executed as
      // anon role -> RLS will likely block them (42501). Only perform the insert when
      // a session is present (user is authenticated in the client).
      final hasSession = signUpRes.session != null;
      if (!hasSession) {
        AppLogger.d('UserRemoteDataSource.createUser: signUp returned no session, skipping profile insert (will mark pending locally)', name: 'UserRemoteDataSource');
        return false; // indicate insert skipped
      }

      // Map domain.User to the remote table 'users' columns. Keep keys lower_snake_case to match DB.
      final row = {
        'id': newUserId,
        'email': user.email.trim().toLowerCase(),
        'name': user.name,
        'role': user.roleId,
        'branch': user.branchId,
        'active': user.active,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };

      AppLogger.d('UserRemoteDataSource.createUser: inserting remote profile row=$row', name: 'UserRemoteDataSource');
      final insertRes = await client.from('users').insert(row).select();
      AppLogger.d('UserRemoteDataSource.createUser: insertRes=$insertRes', name: 'UserRemoteDataSource');
      return true;
    } catch (e) {
      AppLogger.d('UserRemoteDataSource.createUser: error during createUser: $e', name: 'UserRemoteDataSource');
      rethrow;
    }
  }

  @override
  Future<void> deleteUser(String userId) async {
    try {
      final current = client.auth.currentUser;
      if (current == null) return;
      if (current.id != userId && current.email != null) return;
      await client.from('users').delete().eq('id', current.id);
    } catch (e) {
      rethrow;
    }
  }

  @override
  Future<List<domain.User>> getUsers({String? roleId, String? branchId}) async {
    // TODO: implement fetching from supabase
    return [];
  }

  @override
  Future<bool> updateUser(domain.User user) async {
    try {
      final current = client.auth.currentUser;
      if (current == null) {
        return false;
      }

      // Only update the remote profile that belongs to the authenticated user.
      if (user.email.trim().toLowerCase() != (current.email ?? '').trim().toLowerCase()) {
  return false;
      }

      final row = {
        'id': current.id,
        'email': user.email.trim().toLowerCase(),
        'name': user.name,
        'role': user.roleId,
        'branch': user.branchId,
        'active': user.active,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      await client.from('users').upsert(row).eq('id', current.id).select();
      return true;
    } catch (e) {
      return false;
    }
  }
}
