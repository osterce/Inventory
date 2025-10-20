import '../local/app_database.dart' show AppDatabase, Employee, EmployeeWarehouse;
import 'package:drift/drift.dart';
import '../local/daos.dart';

abstract class EmployeesLocalDataSource {
  Future<List<Employee>> getAllEmployees();
  Stream<List<Employee>> watchAllEmployees();
  Future<void> insertOrUpdateEmployee(Insertable<Employee> e);
  Future<void> deleteEmployee(String id);
  Future<List<EmployeeWarehouse>> getEmployeeWarehouses();
  Future<void> insertEmployeeWarehouse(Insertable<EmployeeWarehouse> ew);
}

class EmployeesLocalDataSourceImpl implements EmployeesLocalDataSource {
  final AppDatabase db;
  late final EmployeesDao _dao;
  EmployeesLocalDataSourceImpl(this.db) {
    _dao = EmployeesDao(db);
  }

  @override
  Future<void> deleteEmployee(String id) async {
    await (db.delete(db.employees)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<List<Employee>> getAllEmployees() => _dao.getAllEmployees();

  @override
  Stream<List<Employee>> watchAllEmployees() => _dao.watchAllEmployees();

  @override
  Future<void> insertOrUpdateEmployee(Insertable<Employee> e) => _dao.insertOrUpdateEmployee(e);

  @override
  Future<List<EmployeeWarehouse>> getEmployeeWarehouses() => _dao.getEmployeeWarehouses();

  @override
  Future<void> insertEmployeeWarehouse(Insertable<EmployeeWarehouse> ew) => _dao.insertEmployeeWarehouse(ew);
}
