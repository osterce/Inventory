import 'package:drift/drift.dart';

class Users extends Table {
  TextColumn get id => text()();
  TextColumn get email => text().withLength(min: 1, max: 255)();
  TextColumn get passwordHash => text().nullable()();
  TextColumn get role => text().withLength(min: 1, max: 100).nullable()();
  BoolColumn get active => boolean().withDefault(Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

class Branches extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 255)();
  TextColumn get address => text().nullable()();
  TextColumn get city => text().nullable()();
  TextColumn get phone => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class AppTokens extends Table {
  TextColumn get key => text()();
  TextColumn get value => text().nullable()();

  @override
  Set<Column> get primaryKey => {key};
}
