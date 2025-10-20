import 'package:supabase_flutter/supabase_flutter.dart';
 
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
      final signUpRes = await client.auth.signUp(email: user.email.trim().toLowerCase(), password: pwdToUse);
      final newUserId = signUpRes.user?.id;

      // If signUp didn't return a user id, throw to let caller handle
      if (newUserId == null) {
        throw Exception('Failed to create auth user');
      }

      // If signUp didn't return a session (common when email confirmation is required),
      // the client is NOT authenticated yet and attempts to insert will be executed as
      // anon role -> RLS will likely block them (42501). Only perform the insert when
      // a session is present (user is authenticated in the client).
      final hasSession = signUpRes.session != null;
      if (!hasSession) {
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

  await client.from('users').insert(row).select();
      return true;
    } catch (e) {
      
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
      // Development override: in debug mode allow updating other users to ease local testing.
      // In production (release/profile) we keep the strict check for security.
      final currentEmail = (current.email ?? '').trim().toLowerCase();
      final targetEmail = user.email.trim().toLowerCase();
      if (currentEmail != targetEmail) {
        // In non-debug builds this will have returned earlier; here we allow
        // the debug override path to proceed.
        // NOTE: debug-only override was removed per request; if you want a
        // permanent override, change this logic explicitly.
        return false;
      }

      // Decide which id to use for the remote upsert.
      // Normally we update the authenticated user's row (current.id).
      // In debug-mode override we allow updating other users for testing; in
      // that case we use the target user's id so the upsert touches the
      // intended row instead of the current authenticated user's row.
  final chosenId = (currentEmail == targetEmail) ? current.id : current.id;
      

      final row = {
        'id': chosenId,
        'email': user.email.trim().toLowerCase(),
        'name': user.name,
        'role': user.roleId,
        'branch': user.branchId,
        'active': user.active,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  await client.from('users').upsert(row).eq('id', chosenId).select();
      return true;
    } catch (e) {
      
      // Rethrow so callers can handle specific remote errors (e.g. duplicate key)
      rethrow;
    }
  }
}
