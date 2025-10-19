import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/branch.dart' as domain;
import '../datasources/branch_local_data_source.dart';
import '../datasources/branch_remote_data_source.dart';
import '../../domain/repositories/branch_repository.dart';
import '../../../../core/data/sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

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
      if (kDebugMode) developer.log('BranchRepository.createBranch: inserted local branch id=${branch.id}', name: 'BranchRepository');
  final connRaw = await connectivity.checkConnectivity();
  if (kDebugMode) developer.log('BranchRepository.createBranch: connectivity.checkConnectivity returned $connRaw', name: 'BranchRepository');
  // Normalise the connectivity result to a string and check for 'none'.
  // This handles both single ConnectivityResult and List<ConnectivityResult> returns
  // without triggering unnecessary type-check lints.
  final connStr = connRaw.toString().toLowerCase();
  final bool online = !connStr.contains('none');
      if (!online) {
        if (kDebugMode) developer.log('BranchRepository.createBranch: offline according to connectivity plugin; skipping remote.createBranch', name: 'BranchRepository');
      }
      if (online) {
        try {
          if (kDebugMode) developer.log('BranchRepository.createBranch: online, calling remote.createBranch', name: 'BranchRepository');
          final resp = await remote.createBranch(branch);
          if (kDebugMode) developer.log('BranchRepository.createBranch: remote.createBranch returned resp=$resp', name: 'BranchRepository');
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
          if (kDebugMode) developer.log('BranchRepository.createBranch: remote.createBranch failed: $e', name: 'BranchRepository');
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
  final ConnectivityResult connRes = connRaw is ConnectivityResult ? connRaw as ConnectivityResult : ConnectivityResult.none;
  final bool online = connRes != ConnectivityResult.none;
      if (online) {
        try {
          await remote.deleteBranch(id);
          await syncService.syncLocalToRemote();
        } catch (_) {}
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
  if (kDebugMode) developer.log('BranchRepository.updateBranch: connectivity.checkConnectivity returned $connRaw', name: 'BranchRepository');
  final connStr = connRaw.toString().toLowerCase();
  final bool online = !connStr.contains('none');
      if (online) {
        try {
          if (kDebugMode) developer.log('BranchRepository.updateBranch: online, calling remote.updateBranch', name: 'BranchRepository');
          final resp = await remote.updateBranch(branch);
          if (kDebugMode) developer.log('BranchRepository.updateBranch: remote.updateBranch returned resp=$resp', name: 'BranchRepository');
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
