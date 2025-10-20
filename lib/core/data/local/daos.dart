import 'package:drift/drift.dart';
import 'app_database.dart';
import 'tables.dart';

part 'daos.g.dart';

@DriftAccessor(tables: [Products])
class ProductsDao extends DatabaseAccessor<AppDatabase> with _$ProductsDaoMixin {
  final AppDatabase db;
  ProductsDao(this.db) : super(db);

  Future<List<Product>> getAllProducts() => select(products).get();
  Stream<List<Product>> watchAllProducts() => select(products).watch();
  Future<void> insertProduct(Insertable<Product> p) => into(products).insert(p);
  Future<void> insertOrUpdateProduct(Insertable<Product> p) => into(products).insertOnConflictUpdate(p);
}

@DriftAccessor(tables: [Inventory])
class InventoryDao extends DatabaseAccessor<AppDatabase> with _$InventoryDaoMixin {
  final AppDatabase db;
  InventoryDao(this.db) : super(db);

  Future<List<InventoryData>> getAllInventory() => select(inventory).get();
  Stream<List<InventoryData>> watchAllInventory() => select(inventory).watch();
  Future<void> insertInventory(Insertable<InventoryData> i) => into(inventory).insert(i);
  Future<void> insertOrUpdateInventory(Insertable<InventoryData> i) => into(inventory).insertOnConflictUpdate(i);
}

@DriftAccessor(tables: [Employees, EmployeeWarehouses])
class EmployeesDao extends DatabaseAccessor<AppDatabase> with _$EmployeesDaoMixin {
  final AppDatabase db;
  EmployeesDao(this.db) : super(db);

  Future<List<Employee>> getAllEmployees() => select(employees).get();
  Stream<List<Employee>> watchAllEmployees() => select(employees).watch();
  Future<void> insertEmployee(Insertable<Employee> e) => into(employees).insert(e);
  Future<void> insertOrUpdateEmployee(Insertable<Employee> e) => into(employees).insertOnConflictUpdate(e);

  Future<List<EmployeeWarehouse>> getEmployeeWarehouses() => select(employeeWarehouses).get();
  Future<void> insertEmployeeWarehouse(Insertable<EmployeeWarehouse> ew) => into(employeeWarehouses).insert(ew);
  Future<void> deleteEmployeeWarehouse(String employeeId, String warehouseId) async {
    await (delete(employeeWarehouses)..where((t) => t.employeeId.equals(employeeId) & t.warehouseId.equals(warehouseId))).go();
  }
}
