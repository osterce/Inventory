import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/branch.dart' as domain;
import '../datasources/branch_local_data_source.dart';
import '../datasources/branch_remote_data_source.dart';
import '../../domain/repositories/branch_repository.dart';
import '../../../../core/data/sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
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
      if (kDebugMode) developer.log('BranchRepository.createBranch: ${branch.name}');
      await local.insertOrUpdateBranch(branch);
      final connRaw = await connectivity.checkConnectivity();
      final bool online = connRaw is ConnectivityResult ? connRaw != ConnectivityResult.none : true;
      if (online) {
        try {
          await remote.createBranch(branch);
          await syncService.syncLocalToRemote();
        } catch (_) {}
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
      final bool online = connRaw is ConnectivityResult ? connRaw != ConnectivityResult.none : true;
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
      final bool online = connRaw is ConnectivityResult ? connRaw != ConnectivityResult.none : true;
      if (online) {
        try {
          await remote.updateBranch(branch);
          await syncService.syncLocalToRemote();
        } catch (_) {}
      }
      return Right(branch);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
