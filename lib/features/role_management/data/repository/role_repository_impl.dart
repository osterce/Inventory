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
      if (kDebugMode) developer.log('RoleRepository.createRole start: ${role.name} id=${role.id}');
      await local.createRole(role);
      if (kDebugMode) developer.log('RoleRepository.createRole: local create completed id=${role.id}');
      try {
        final localRows = await local.getRoles();
        domain.Role? found;
        try {
          found = localRows.firstWhere((r) => r.id == role.id);
        } catch (_) {
          found = null;
        }
        if (kDebugMode) developer.log('RoleRepository.createRole: local readback ${found != null ? 'found' : 'missing'} id=${role.id}');
      } catch (e) {
        if (kDebugMode) developer.log('RoleRepository.createRole: local readback error $e');
      }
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
          if (kDebugMode) developer.log('RoleRepository.createRole: attempting remote create id=${role.id}');
          await remote.createRole(role);
          if (kDebugMode) developer.log('RoleRepository.createRole: remote create succeeded id=${role.id}');
          await syncService.syncLocalToRemote();
          if (kDebugMode) developer.log('RoleRepository.createRole: syncLocalToRemote completed id=${role.id}');
          try {
            final remoteRow = await remote.getRoleById(role.id);
            if (kDebugMode) developer.log('RoleRepository.createRole: remote readback ${remoteRow != null ? 'found' : 'missing'} id=${role.id}');
          } catch (e) {
            if (kDebugMode) developer.log('RoleRepository.createRole: remote readback error $e');
          }
        } catch (e, st) {
          if (kDebugMode) developer.log('RoleRepository.createRole: remote create failed id=${role.id} error=$e', error: e, stackTrace: st);
        }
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
      if (kDebugMode) developer.log('RoleRepository.updateRole start id=${role.id} isActive=${role.isActive}');
      await local.updateRole(role);
      if (kDebugMode) developer.log('RoleRepository.updateRole: local update completed id=${role.id}');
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
          if (kDebugMode) developer.log('RoleRepository.updateRole: attempting remote update id=${role.id}');
          await remote.updateRole(role);
          if (kDebugMode) developer.log('RoleRepository.updateRole: remote update succeeded id=${role.id}');
          await syncService.syncLocalToRemote();
          if (kDebugMode) developer.log('RoleRepository.updateRole: syncLocalToRemote completed id=${role.id}');
        } catch (e, st) {
          if (kDebugMode) {
            developer.log('RoleRepository.updateRole: remote update failed id=${role.id} error=$e', error: e, stackTrace: st);
          }
        }
      }
      return Right(role);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
