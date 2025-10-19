import 'package:inventory/core/data/local/app_database.dart' as local_db;
import 'package:drift/drift.dart' show Value;
import '../../domain/entities/role.dart' as domain;
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

abstract class RoleLocalDataSource {
  Future<void> createRole(domain.Role role);
  Future<List<domain.Role>> getRoles();
  Future<void> updateRole(domain.Role role);
  Future<void> deleteRole(String id);
}

class RoleLocalDataSourceImpl implements RoleLocalDataSource {
  final local_db.AppDatabase db;
  RoleLocalDataSourceImpl(this.db);

  @override
  Future<void> createRole(domain.Role role) async {
    if (kDebugMode) developer.log('RoleLocalDataSource.createRole ${role.name}');
    await db.insertOrUpdateRole(local_db.RolesCompanion(
      id: Value(role.id),
      name: Value(role.name),
      description: role.description == null || role.description!.isEmpty ? const Value.absent() : Value(role.description!),
      // store permissions as string
      // if null/empty, insert absent
      // use createdAt/updatedAt as text ISO
      // drift Role generated fields types assumed to be text for simplicity
      // TODO: adjust if types differ
      // permissions
      // createdAt/updatedAt omitted on insert (db default)
      permissions: role.permissions == null || role.permissions!.isEmpty ? const Value.absent() : Value(role.permissions!),
      isActive: Value(role.isActive),
    ));
  }

  @override
  Future<void> deleteRole(String id) async {
    await (db.delete(db.roles)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<List<domain.Role>> getRoles() async {
    final rows = await db.getAllRoles();
  return rows.map((r) => domain.Role(id: r.id, name: r.name, description: r.description, permissions: r.permissions, isActive: r.isActive, createdAt: r.createdAt, updatedAt: r.updatedAt)).toList();
  }

  @override
  Future<void> updateRole(domain.Role role) async {
    if (kDebugMode) developer.log('RoleLocalDataSource.updateRole ${role.id}');
    await db.insertOrUpdateRole(local_db.RolesCompanion(
      id: Value(role.id),
      name: Value(role.name),
      description: role.description == null || role.description!.isEmpty ? const Value.absent() : Value(role.description!),
      permissions: role.permissions == null || role.permissions!.isEmpty ? const Value.absent() : Value(role.permissions!),
      isActive: Value(role.isActive),
    ));
  }
}
