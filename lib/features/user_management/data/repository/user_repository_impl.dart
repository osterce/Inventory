import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/user.dart' as domain;
import '../datasources/user_local_data_source.dart';
import '../datasources/user_remote_data_source.dart';
import '../../domain/repositories/user_repository.dart';
import '../../../../core/data/sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'dart:io';
import 'dart:developer' as developer;

class UserRepositoryImpl implements UserRepository {
  final UserLocalDataSource local;
  final UserRemoteDataSource remote;
  final SyncService syncService;
  final Connectivity connectivity;

  UserRepositoryImpl({required this.local, required this.remote, required this.syncService, required this.connectivity});

  // Perform a robust online check: first consult connectivity_plus, then
  // as a fallback perform a quick DNS lookup to ensure actual internet reachability.
  Future<bool> _isOnline() async {
    try {
      final connRaw = await connectivity.checkConnectivity();
      final connStr = connRaw.toString().toLowerCase();
      bool online = !connStr.contains('none');

      if (!online) {
        // Fallback: attempt DNS lookup to verify internet access.
        try {
          final result = await InternetAddress.lookup('example.com').timeout(const Duration(seconds: 3));
          online = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
          
        } catch (e) {
          
          online = false;
        }
      }
      return online;
    } catch (e) {
      
      return false;
    }
  }

  @override
  Future<Either<Failure, domain.User>> createUser(domain.User user, {String? password}) async {
    try {
      
      // create local first
      await local.createUser(user);
      
      // attempt remote if online
  final bool online = await _isOnline();
  if (online) {
        try {
          
          final inserted = await remote.createUser(user, password: password);
          if (inserted) {
            
          } else {
            
            // mark local row as pending remote insert
            try {
              await local.markUserPendingRemoteInsert(user.id);
            } catch (_) {}
          }
          await syncService.syncLocalToRemote();
          
        } catch (_) {}
      }
      return Right(user);
    } catch (e) {
      
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<domain.User>>> getUsers({String? roleId, String? branchId}) async {
    try {
      final users = await local.getUsers(roleId: roleId, branchId: branchId);
      // Distinguish numeric local ids from remote UUIDs.
      final numericId = RegExp(r'^\d+');
      final localOnly = users.where((u) => numericId.hasMatch(u.id)).toList();
      final remoteOnly = users.where((u) => !numericId.hasMatch(u.id)).toList();
      if (kDebugMode) {
        // final ids = users.map((u) => u.id).toList();
        // logging removed
      }
      // Return combined list: local-created first, then remote users.
      final combined = <domain.User>[];
      combined.addAll(localOnly);
      combined.addAll(remoteOnly);
      return Right(combined);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, domain.User>> updateUser(domain.User user) async {
    try {
      try {
        developer.log('updateUser: starting local update for user id=${user.id} email=${user.email}', name: 'user_repo');
      } catch (_) {}
      await local.updateUser(user);
      try { developer.log('updateUser: local update completed for user id=${user.id}', name: 'user_repo'); } catch (_) {}
  final bool online = await _isOnline();
  if (online) {
        try {
          developer.log('updateUser: online=true, attempting remote.updateUser for id=${user.id} email=${user.email}', name: 'user_repo');
          final updated = await remote.updateUser(user);
          developer.log('updateUser: remote.updateUser returned=$updated for id=${user.id}', name: 'user_repo');
          if (!updated) {
            // If remote update wasn't performed (no session or mismatch), mark pending
            try {
              developer.log('updateUser: remote.updateUser indicated no-op, marking pending for id=${user.id}', name: 'user_repo');
              await local.markUserPendingRemoteInsert(user.id);
            } catch (e) {
              developer.log('updateUser: error marking pending remote insert for id=${user.id} err=${e.toString()}', name: 'user_repo');
            }
          }
        } on PostgrestException catch (e) {
          developer.log('updateUser: PostgrestException for id=${user.id} msg=${e.message}', name: 'user_repo');
          // Surface Postgrest errors to the UI
          return Left(Failure(e.message));
        } catch (e) {
          developer.log('updateUser: remote update failed for id=${user.id} err=${e.toString()}', name: 'user_repo');
          // Other errors: fall back to marking pending
          try {
            await local.markUserPendingRemoteInsert(user.id);
          } catch (e2) {
            developer.log('updateUser: error marking pending remote insert (fallback) for id=${user.id} err=${e2.toString()}', name: 'user_repo');
          }
        }
          await syncService.syncLocalToRemote();
        
      } else {
        // Offline: mark local row as pending so sync will push it when connectivity is restored
        
        try {
          developer.log('updateUser: offline - marking user id=${user.id} pending for remote sync', name: 'user_repo');
          await local.markUserPendingRemoteInsert(user.id);
        } catch (_) {}
      }
      return Right(user);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Unit>> deleteUser(String userId) async {
    try {
      await local.deleteUser(userId);
  final bool online = await _isOnline();
  if (online) {
        try {
          await remote.deleteUser(userId);
          await syncService.syncLocalToRemote();
        } catch (_) {}
      }
      return Right(unit);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
