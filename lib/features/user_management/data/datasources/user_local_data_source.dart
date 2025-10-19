import '../../../../core/data/local/app_database.dart' as local_db;
import 'package:drift/drift.dart' show Value;
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import '../../domain/entities/user.dart' as domain;

abstract class UserLocalDataSource {
  Future<void> createUser(domain.User user);
  Future<List<domain.User>> getUsers({String? roleId, String? branchId});
  Future<void> updateUser(domain.User user);
  Future<void> deleteUser(String userId);
}

class UserLocalDataSourceImpl implements UserLocalDataSource {
  final local_db.AppDatabase db;
  UserLocalDataSourceImpl(this.db);

  @override
  Future<void> createUser(domain.User user) async {
    if (kDebugMode) developer.log('UserLocalDataSource.createUser inserting ${user.email}', name: 'UserLocalDataSource');
    final roleValue = user.roleId.isEmpty ? 'user' : user.roleId;
    if (user.roleId.isEmpty && kDebugMode) developer.log('No role provided for ${user.email}, applying default role="user"', name: 'UserLocalDataSource');
    await db.insertOrUpdateUser(local_db.UsersCompanion(
      id: Value(user.id),
      email: Value(user.email),
      name: user.name == null || user.name!.isEmpty ? const Value.absent() : Value(user.name!),
      passwordHash: const Value.absent(),
      role: Value(roleValue),
      active: Value(true),
    ));
    if (kDebugMode) developer.log('UserLocalDataSource.createUser inserted user row for ${user.email}', name: 'UserLocalDataSource');
    // link user to branch
    await db.insertUserBranch(local_db.UserBranchesCompanion(
      userId: Value(user.id),
      branchId: Value(user.branchId),
    ));
    if (kDebugMode) developer.log('UserLocalDataSource.createUser inserted user_branch link for ${user.email} -> ${user.branchId}', name: 'UserLocalDataSource');
  }

  @override
  Future<void> deleteUser(String userId) async {
    await (db.delete(db.users)..where((t) => t.id.equals(userId))).go();
    // remove branch links for this user
    await (db.delete(db.userBranches)..where((t) => t.userId.equals(userId))).go();
  }

  @override
  Future<List<domain.User>> getUsers({String? roleId, String? branchId}) async {
    final query = db.select(db.users);
    if (roleId != null) query.where((u) => u.role.equals(roleId));
    final rows = await query.get();

    // Load user->branch links and build a mapping so each returned User has its branchId
    final userBranches = await db.getAllUserBranches();
    final Map<String, String> userToBranch = {};
    for (final ub in userBranches) {
      if (!userToBranch.containsKey(ub.userId)) {
        userToBranch[ub.userId] = ub.branchId;
      }
    }

    var users = rows.map((r) => domain.User(
          id: r.id,
          email: r.email,
          name: r.name,
          active: r.active,
          roleId: r.role ?? '',
          branchId: userToBranch[r.id] ?? '',
        )).toList();

    // If a branchId filter was provided, filter by the resolved link
    if (branchId != null) {
      users = users.where((u) => u.branchId == branchId).toList();
    }

    return users;
  }

  @override
  Future<void> updateUser(domain.User user) async {
    final roleValue = user.roleId.isEmpty ? 'user' : user.roleId;
    if (user.roleId.isEmpty && kDebugMode) developer.log('No role provided for ${user.email} on update, applying default role="user"', name: 'UserLocalDataSource');
    await db.insertOrUpdateUser(local_db.UsersCompanion(
      id: Value(user.id),
      email: Value(user.email),
      name: user.name == null || user.name!.isEmpty ? const Value.absent() : Value(user.name!),
      role: Value(roleValue),
      active: Value(user.active),
    ));
    // update branch link: remove existing for this user, then add new
    await (db.delete(db.userBranches)..where((t) => t.userId.equals(user.id))).go();
    await db.insertUserBranch(local_db.UserBranchesCompanion(
      userId: Value(user.id),
      branchId: Value(user.branchId),
    ));
    if (kDebugMode) developer.log('UserLocalDataSource.updateUser inserted user_branch link for ${user.email} -> ${user.branchId}', name: 'UserLocalDataSource');
  }
}
