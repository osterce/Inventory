import 'package:supabase_flutter/supabase_flutter.dart';
 
import '../../domain/entities/user.dart' as domain;
import 'dart:math';
import 'dart:convert';
import 'dart:developer' as developer;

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
  developer.log('UserRemote: signUp attempt email=${user.email}', name: 'user_remote');
  final signUpRes = await client.auth.signUp(email: user.email.trim().toLowerCase(), password: pwdToUse);
  developer.log('UserRemote: signUp result userId=${signUpRes.user?.id} hasSession=${signUpRes.session != null}', name: 'user_remote');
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
        developer.log('UserRemote: signUp returned no session, skipping insert for email=${user.email}', name: 'user_remote');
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

      developer.log('UserRemote: inserting user row to table users id=${row['id']} payload=${row.toString()}', name: 'user_remote');
      await client.from('users').insert(row).select();
      developer.log('UserRemote: insert completed for id=${row['id']}', name: 'user_remote');
      return true;
    } catch (e) {
      developer.log('UserRemote: createUser error for email=${user.email} err=${e.toString()}', name: 'user_remote');
      rethrow;
    }
  }

  @override
  Future<void> deleteUser(String userId) async {
    try {
      final current = client.auth.currentUser;
      developer.log('UserRemote: deleteUser attempt userId=$userId current=${current?.id}', name: 'user_remote');
      if (current == null) return;
      if (current.id != userId && current.email != null) return;
      await client.from('users').delete().eq('id', current.id);
      developer.log('UserRemote: deleteUser completed for id=${current.id}', name: 'user_remote');
    } catch (e) {
      developer.log('UserRemote: deleteUser error for id=$userId err=${e.toString()}', name: 'user_remote');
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
      developer.log('UserRemote: updateUser start id=${user.id} email=${user.email}', name: 'user_remote');
      final current = client.auth.currentUser;
      // Allow update for any user id provided by the caller.
      // WARNING: this removes the client-side protection that prevented a
      // signed-in user from updating other users. Ensure your Supabase RLS
      // policies and auth model are appropriate for this change.
      final currentEmail = (current?.email ?? '').trim().toLowerCase();
      final targetEmail = user.email.trim().toLowerCase();
      if (current == null) {
        developer.log('UserRemote: no authenticated user in client, proceeding with upsert for id=${user.id} (request will run as anon)', name: 'user_remote');
      } else if (currentEmail != targetEmail) {
        developer.log('UserRemote: authenticated as $currentEmail but updating target $targetEmail — proceeding due to removed restriction', name: 'user_remote');
      }

      // Use the target user's id for the upsert so the remote row is updated.
      final chosenId = user.id;
      

      final row = {
        'id': chosenId,
        'email': user.email.trim().toLowerCase(),
        'name': user.name,
        'role': user.roleId,
        'branch': user.branchId,
        'active': user.active,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

    developer.log('UserRemote: upserting user id=$chosenId payload=${row.toString()}', name: 'user_remote');
  await client.from('users').upsert(row).eq('id', chosenId).select();
    developer.log('UserRemote: upsert completed for id=$chosenId', name: 'user_remote');
    return true;
    } catch (e) {
      developer.log('UserRemote: updateUser error for id=${user.id} err=${e.toString()}', name: 'user_remote');
      // Rethrow so callers can handle specific remote errors (e.g. duplicate key)
      rethrow;
    }
  }
}
