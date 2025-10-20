import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/branch.dart' as domain;
import '../datasources/branch_local_data_source.dart';
import '../datasources/branch_remote_data_source.dart';
import '../../domain/repositories/branch_repository.dart';
import '../../../../core/data/sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
// logging removed
import 'dart:developer' as developer;

class BranchRepositoryImpl implements BranchRepository {
  final BranchLocalDataSource local;
  final BranchRemoteDataSource remote;
  final SyncService syncService;
  final Connectivity connectivity;

  BranchRepositoryImpl({required this.local, required this.remote, required this.syncService, required this.connectivity});

  @override
  Future<Either<Failure, domain.Branch>> createBranch(domain.Branch branch) async {
    try {
      // create/update branch locally
      await local.insertOrUpdateBranch(branch);
  // inserted local branch
  final connRaw = await connectivity.checkConnectivity();
  // connectivity check result
  // Normalise the connectivity result to a string and check for 'none'.
  // This handles both single ConnectivityResult and List<ConnectivityResult> returns
  // without triggering unnecessary type-check lints.
  final connStr = connRaw.toString().toLowerCase();
  final bool online = !connStr.contains('none');
      if (!online) {
  // offline according to connectivity plugin; skipping remote.createBranch
      }
      if (online) {
        try {
          // online, calling remote.createBranch
          final resp = await remote.createBranch(branch);
          // remote.createBranch returned
          // If remote returned timestamps or normalized id, update local row
          if (resp != null) {
            try {
              final createdAt = resp.containsKey('created_at') && resp['created_at'] != null
                  ? DateTime.tryParse(resp['created_at'] as String)
                  : null;
              final updatedAt = resp.containsKey('updated_at') && resp['updated_at'] != null
                  ? DateTime.tryParse(resp['updated_at'] as String)
                  : null;
              final remoteId = resp['id']?.toString();
              final updatedBranch = domain.Branch(
                id: remoteId ?? branch.id,
                name: branch.name,
                address: branch.address,
                city: branch.city,
                isActive: branch.isActive,
                createdAt: createdAt ?? branch.createdAt,
                updatedAt: updatedAt ?? branch.updatedAt,
              );
              await local.insertOrUpdateBranch(updatedBranch);
            } catch (_) {}
          }
          await syncService.syncLocalToRemote();
        } catch (e) {
          // remote.createBranch failed
        }
      }
      return Right(branch);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> deleteBranch(String id) async {
    try {
      await local.deleteBranch(id);
  final connRaw = await connectivity.checkConnectivity();
  final connStr = connRaw.toString().toLowerCase();
  final bool online = !connStr.contains('none');
      if (online) {
        try {
          // Log before attempting remote delete
          await remote.deleteBranch(id);
          await syncService.syncLocalToRemote();
        } catch (e) {
          // surface error to logs for debugging
          // log error instead of printing
          developer.log('branch_repository:delete - remote.deleteBranch failed id=$id error=$e', name: 'branch_repository', error: e);
        }
      } else {
        developer.log('branch_repository:delete - offline, remote.deleteBranch skipped for id=$id', name: 'branch_repository');
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<domain.Branch>>> getBranches() async {
    try {
      final branches = await local.getAllBranches();
      return Right(branches);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, domain.Branch>> updateBranch(domain.Branch branch) async {
    try {
      await local.insertOrUpdateBranch(branch);
  final connRaw = await connectivity.checkConnectivity();
  final connStr = connRaw.toString().toLowerCase();
  final bool online = !connStr.contains('none');
      if (online) {
        try {
          // online, calling remote.updateBranch
          final resp = await remote.updateBranch(branch);
          // remote.updateBranch returned
          if (resp != null) {
            try {
              final updatedAt = resp.containsKey('updated_at') && resp['updated_at'] != null
                  ? DateTime.tryParse(resp['updated_at'] as String)
                  : branch.updatedAt;
              final updatedBranch = domain.Branch(
                id: resp['id']?.toString() ?? branch.id,
                name: branch.name,
                address: branch.address,
                city: branch.city,
                isActive: branch.isActive,
                createdAt: branch.createdAt,
                updatedAt: updatedAt,
              );
              await local.insertOrUpdateBranch(updatedBranch);
            } catch (_) {}
          }
          await syncService.syncLocalToRemote();
        } catch (_) {}
      }
      return Right(branch);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
