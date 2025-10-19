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
  Future<Either<Failure, domain.User>> createUser(domain.User user) async {
    try {
      if (kDebugMode) developer.log('UserRepository.createUser start: ${user.email}', name: 'UserRepository');
      // create local first
      await local.createUser(user);
      if (kDebugMode) developer.log('Local createUser succeeded for ${user.email}', name: 'UserRepository');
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
          if (kDebugMode) developer.log('Connectivity online, attempting remote.createUser for ${user.email}', name: 'UserRepository');
          await remote.createUser(user);
          if (kDebugMode) developer.log('Remote createUser succeeded for ${user.email}', name: 'UserRepository');
          await syncService.syncLocalToRemote();
          if (kDebugMode) developer.log('syncLocalToRemote completed after creating ${user.email}', name: 'UserRepository');
        } catch (_) {}
      }
      return Right(user);
    } catch (e) {
      if (kDebugMode) developer.log('UserRepository.createUser failed: $e', name: 'UserRepository');
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<domain.User>>> getUsers({String? roleId, String? branchId}) async {
    try {
      final users = await local.getUsers(roleId: roleId, branchId: branchId);
      return Right(users);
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
          await remote.updateUser(user);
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
