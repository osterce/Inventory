import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/role.dart' as domain;
import '../datasources/role_local_data_source.dart';
import '../datasources/role_remote_data_source.dart';
import '../../domain/repositories/role_repository.dart';
import '../../../../core/data/sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

class RoleRepositoryImpl implements RoleRepository {
  final RoleLocalDataSource local;
  final RoleRemoteDataSource remote;
  final SyncService syncService;
  final Connectivity connectivity;

  RoleRepositoryImpl({required this.local, required this.remote, required this.syncService, required this.connectivity});

  @override
  Future<Either<Failure, domain.Role>> createRole(domain.Role role) async {
    try {
      if (kDebugMode) developer.log('RoleRepository.createRole start: ${role.name}');
      await local.createRole(role);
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
          await remote.createRole(role);
          await syncService.syncLocalToRemote();
        } catch (_) {}
      }
      return Right(role);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteRole(String id) async {
    try {
      await local.deleteRole(id);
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
          await remote.deleteRole(id);
          await syncService.syncLocalToRemote();
        } catch (_) {}
      }
      return Right(null);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<domain.Role>>> getRoles() async {
    try {
      final roles = await local.getRoles();
      return Right(roles);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, domain.Role>> updateRole(domain.Role role) async {
    try {
      await local.updateRole(role);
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
          await remote.updateRole(role);
          await syncService.syncLocalToRemote();
        } catch (_) {}
      }
      return Right(role);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
