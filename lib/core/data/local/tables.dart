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
  TextColumn get branchId => text()();
  BoolColumn get isActive => boolean().withDefault(Constant(true))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
