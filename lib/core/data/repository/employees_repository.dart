import 'package:dartz/dartz.dart';
import '../local/app_database.dart' show Employee;
import '../datasources/employees_local_data_source.dart';
import '../datasources/employees_remote_data_source.dart';
import '../../error/failure.dart';
import '../sync/sync_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:developer' as developer;

abstract class EmployeesRepository {
  Future<void> init();
  Future<Either<Failure, bool>> createEmployee(Employee e);
  Future<Either<Failure, List<Employee>>> getAllEmployees();
  Future<Either<Failure, bool>> updateEmployee(Employee e);
  Future<Either<Failure, bool>> deleteEmployee(String id);
}

class EmployeesRepositoryImpl implements EmployeesRepository {
  final EmployeesLocalDataSource local;
  final EmployeesRemoteDataSource remote;
  final SyncService syncService;
  final Connectivity connectivity;

  EmployeesRepositoryImpl({required this.local, required this.remote, required this.syncService, required this.connectivity});

  @override
  Future<void> init() async {
    await Future.value();
  }

  @override
  Future<Either<Failure, bool>> createEmployee(Employee e) async {
    try {
      developer.log('employee:create - inserting local: ${e.id} ${e.name}', name: 'employee_repository');
      await local.insertOrUpdateEmployee(e);
      final connRaw = await connectivity.checkConnectivity();
      final connStr = connRaw.toString().toLowerCase();
      final bool online = !connStr.contains('none');
      if (online) {
        try {
          final resp = await remote.createEmployee(e);
          if (resp != null) {
            try {
              // apply remote timestamps or ids if needed
              await local.insertOrUpdateEmployee(Employee(
                id: resp['id']?.toString() ?? e.id,
                name: resp['name']?.toString() ?? e.name,
                email: resp['email']?.toString() ?? e.email,
                roleId: resp['role_id']?.toString() ?? e.roleId,
                branchId: resp['branch_id']?.toString() ?? e.branchId,
                isActive: resp.containsKey('is_active') ? (resp['is_active'] == true) : e.isActive,
                createdAt: resp.containsKey('created_at') && resp['created_at'] != null ? DateTime.tryParse(resp['created_at'] as String) : e.createdAt,
                updatedAt: resp.containsKey('updated_at') && resp['updated_at'] != null ? DateTime.tryParse(resp['updated_at'] as String) : e.updatedAt,
              ));
            } catch (_) {}
          }
          try {
            await syncService.syncLocalToRemote();
          } catch (ee, st) {
            developer.log('employee:create - sync failed: $ee', name: 'employee_repository', error: ee, stackTrace: st);
          }
        } catch (er) {
          developer.log('employee:create - remote exception: $er', name: 'employee_repository', error: er);
        }
      }
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<Employee>>> getAllEmployees() async {
    try {
      final emps = await local.getAllEmployees();
      return Right(emps);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> updateEmployee(Employee e) async {
    try {
      await local.insertOrUpdateEmployee(e);
      try {
        final connRaw = await connectivity.checkConnectivity();
        final connStr = connRaw.toString().toLowerCase();
        final bool online = !connStr.contains('none');
        if (online) {
          final resp = await remote.updateEmployee(e);
          if (resp != null) {
            // apply remote timestamps if present
            await local.insertOrUpdateEmployee(Employee(
              id: resp['id']?.toString() ?? e.id,
              name: resp['name']?.toString() ?? e.name,
              email: resp['email']?.toString() ?? e.email,
              roleId: resp['role_id']?.toString() ?? e.roleId,
              branchId: resp['branch_id']?.toString() ?? e.branchId,
              isActive: resp.containsKey('is_active') ? (resp['is_active'] == true) : e.isActive,
              createdAt: resp.containsKey('created_at') && resp['created_at'] != null ? DateTime.tryParse(resp['created_at'] as String) : e.createdAt,
              updatedAt: resp.containsKey('updated_at') && resp['updated_at'] != null ? DateTime.tryParse(resp['updated_at'] as String) : e.updatedAt,
            ));
          }
        }
      } catch (_) {}
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> deleteEmployee(String id) async {
    try {
      await local.deleteEmployee(id);
      try {
        await remote.deleteEmployee(id);
      } catch (_) {}
      return Right(true);
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
