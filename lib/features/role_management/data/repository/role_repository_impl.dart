import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/role.dart' as domain;
import '../datasources/role_local_data_source.dart';
import '../datasources/role_remote_data_source.dart';
import '../../domain/repositories/role_repository.dart';
import '../../../../core/data/sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
// logging removed

class RoleRepositoryImpl implements RoleRepository {
  final RoleLocalDataSource local;
  final RoleRemoteDataSource remote;
  final SyncService syncService;
  final Connectivity connectivity;

  RoleRepositoryImpl({required this.local, required this.remote, required this.syncService, required this.connectivity});

  Future<bool> _checkOnline() async {
    try {
      final connRaw = await connectivity.checkConnectivity();
      final connStr = connRaw.toString().toLowerCase();
      if (connStr.contains('none')) return false;
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Either<Failure, domain.Role>> createRole(domain.Role role) async {
    try {
  // createRole start
      await local.createRole(role);
  // local create completed
      try {
        await local.getRoles();
        // local readback completed
      } catch (e) {
        // local readback error
      }
      final bool online = await _checkOnline();
      if (online) {
        try {
          // attempting remote create
          await remote.createRole(role);
          // remote create succeeded
          await syncService.syncLocalToRemote();
          // syncLocalToRemote completed
          try {
            await remote.getRoleById(role.id);
          } catch (e) {
            // remote readback error
          }
        } catch (e) {
          // remote create failed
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
      final bool online = await _checkOnline();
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
  // updateRole start
  await local.updateRole(role);
  // local update completed
      final bool online = await _checkOnline();
      if (online) {
        try {
          // attempting remote update
          await remote.updateRole(role);
          // remote update succeeded
          await syncService.syncLocalToRemote();
          // syncLocalToRemote completed
        } catch (e) {
          // remote update failed
        }
      }
      return Right(role);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
