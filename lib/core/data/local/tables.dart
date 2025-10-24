import 'package:drift/drift.dart';

class Users extends Table {
  TextColumn get id => text()();
  TextColumn get email => text().withLength(min: 1, max: 255)();
  TextColumn get name => text().withLength(min: 1, max: 255).nullable()();
  TextColumn get passwordHash => text().nullable()();
  TextColumn get role => text().withLength(min: 1, max: 100).nullable()();
  BoolColumn get active => boolean().withDefault(Constant(true))();
  BoolColumn get pendingRemoteInsert => boolean().named('pending_remote_insert').withDefault(Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class Branches extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 255)();
  TextColumn get address => text().nullable()();
  TextColumn get city => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Roles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get description => text().nullable()();
  // JSON string or serialized permissions
  TextColumn get permissions => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Link table to associate users with branches (many-to-one via this mapping)
class UserBranches extends Table {
  TextColumn get userId => text()();
  TextColumn get branchId => text()();

  @override
  Set<Column> get primaryKey => {userId, branchId};
}

class AppTokens extends Table {
  TextColumn get key => text()();
  TextColumn get value => text().nullable()();

  @override
  Set<Column> get primaryKey => {key};
}

class Warehouses extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 255)();
  TextColumn get description => text().nullable()();
  TextColumn get branchId => text().named('branch_id').references(Branches, #id)();
  BoolColumn get isActive => boolean().withDefault(Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Products available in the catalogue. Products can be stored in multiple
/// warehouses. The many-to-many relation is modelled by `inventory`.
class Products extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 255)();
  TextColumn get description => text().nullable()();
  RealColumn get price => real().withDefault(Constant(0.0))();
  TextColumn get sku => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Inventory/stock table representing product quantities per warehouse.
/// Each record links a product with a warehouse and a quantity.
class Inventory extends Table {
  TextColumn get id => text()();
  TextColumn get productId => text().named('product_id').references(Products, #id)();
  TextColumn get warehouseId => text().named('warehouse_id').references(Warehouses, #id)();
  IntColumn get quantity => integer().withDefault(Constant(0))();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Employees (users) linked to a branch and optionally to many warehouses.
class Employees extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 255)();
  TextColumn get email => text().withLength(min: 1, max: 255)();
  TextColumn get roleId => text().nullable()();
  TextColumn get branchId => text().named('branch_id').references(Branches, #id)();
  BoolColumn get isActive => boolean().withDefault(Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Many-to-many mapping between employees and warehouses.
class EmployeeWarehouses extends Table {
  TextColumn get employeeId => text().named('employee_id').references(Employees, #id)();
  TextColumn get warehouseId => text().named('warehouse_id').references(Warehouses, #id)();

  @override
  Set<Column> get primaryKey => {employeeId, warehouseId};
}

/// Many-to-many mapping between warehouses and branches. Allows a warehouse
/// to be associated with multiple branches and vice-versa.
class WarehouseBranches extends Table {
  TextColumn get warehouseId => text().named('warehouse_id').references(Warehouses, #id)();
  TextColumn get branchId => text().named('branch_id').references(Branches, #id)();

  @override
  Set<Column> get primaryKey => {warehouseId, branchId};
}

/// Records transfers of product quantity between warehouses.
class Transfers extends Table {
  TextColumn get id => text()();
  TextColumn get productId => text().named('product_id').references(Products, #id)();
  TextColumn get fromWarehouseId => text().named('from_warehouse_id').references(Warehouses, #id)();
  TextColumn get toWarehouseId => text().named('to_warehouse_id').references(Warehouses, #id)();
  IntColumn get quantity => integer().withDefault(Constant(0))();
  TextColumn get userId => text().named('user_id').nullable()();
  DateTimeColumn get createdAt => dateTime().named('created_at').nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
