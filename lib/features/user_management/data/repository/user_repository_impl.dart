import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/user.dart' as domain;
import '../datasources/user_local_data_source.dart';
import '../datasources/user_remote_data_source.dart';
import '../../domain/repositories/user_repository.dart';
import '../../../../core/data/sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

class UserRepositoryImpl implements UserRepository {
  final UserLocalDataSource local;
  final UserRemoteDataSource remote;
  final SyncService syncService;
  final Connectivity connectivity;

  UserRepositoryImpl({required this.local, required this.remote, required this.syncService, required this.connectivity});

  @override
  Future<Either<Failure, domain.User>> createUser(domain.User user, {String? password}) async {
    try {
      
      // create local first
      await local.createUser(user);
      
      // attempt remote if online
  final dynamic connRaw = await connectivity.checkConnectivity();
  final bool online;
  if (connRaw is ConnectivityResult) {
    online = connRaw != ConnectivityResult.none;
  } else if (connRaw is List<ConnectivityResult>) {
    online = connRaw.isNotEmpty && !connRaw.contains(ConnectivityResult.none);
  } else {
    online = true;
  }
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
      // Distinguish numeric local ids from remote UUIDs for logging.
      final numericId = RegExp(r'^\d+4');
      final localOnly = users.where((u) => numericId.hasMatch(u.id)).toList();
      final remoteOnly = users.where((u) => !numericId.hasMatch(u.id)).toList();
      if (kDebugMode) {
        final ids = users.map((u) => u.id).toList();
        developer.log('UserRepositoryImpl.getUsers: fetched=${users.length} localOnly=${localOnly.length} remoteOnly=${remoteOnly.length} ids=$ids', name: 'UserRepository');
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
      await local.updateUser(user);
  final dynamic connRaw = await connectivity.checkConnectivity();
  final bool online;
  if (connRaw is ConnectivityResult) {
    online = connRaw != ConnectivityResult.none;
  } else if (connRaw is List<ConnectivityResult>) {
    online = connRaw.isNotEmpty && !connRaw.contains(ConnectivityResult.none);
  } else {
    online = true;
  }
  if (online) {
        try {
          final updated = await remote.updateUser(user);
          if (!updated) {
            // If remote update wasn't performed (no session or mismatch), mark pending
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
  Future<Either<Failure, Unit>> deleteUser(String userId) async {
    try {
      await local.deleteUser(userId);
  final dynamic connRaw = await connectivity.checkConnectivity();
  final bool online;
  if (connRaw is ConnectivityResult) {
    online = connRaw != ConnectivityResult.none;
  } else if (connRaw is List<ConnectivityResult>) {
    online = connRaw.isNotEmpty && !connRaw.contains(ConnectivityResult.none);
  } else {
    online = true;
  }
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
