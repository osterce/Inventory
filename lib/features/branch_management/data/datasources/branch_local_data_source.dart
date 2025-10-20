import 'package:drift/drift.dart';
import '../../../../core/data/local/app_database.dart';
import '../../domain/entities/branch.dart';

abstract class BranchLocalDataSource {
  Future<List<Branch>> getAllBranches();
  Stream<List<Branch>> watchAllBranches();
  Future<void> insertOrUpdateBranch(Branch branch);
  Future<void> deleteBranch(String id);
}

class BranchLocalDataSourceImpl implements BranchLocalDataSource {
  final AppDatabase db;
  BranchLocalDataSourceImpl(this.db);

  @override
  Future<List<Branch>> getAllBranches() async {
    final rows = await db.getAllBranches();
    return rows
        .map((r) => Branch(
              id: r.id,
              name: r.name,
              address: r.address ?? '',
              city: r.city ?? '',
              isActive: r.isActive,
              createdAt: r.createdAt,
              updatedAt: r.updatedAt,
            ))
        .toList();
  }

  @override
  Stream<List<Branch>> watchAllBranches() {
    return db.watchAllBranches().map((rows) => rows
        .map((r) => Branch(
              id: r.id,
              name: r.name,
              address: r.address ?? '',
              city: r.city ?? '',
              isActive: r.isActive,
              createdAt: r.createdAt,
              updatedAt: r.updatedAt,
            ))
        .toList());
  }

  @override
  Future<void> insertOrUpdateBranch(Branch branch) async {
    await db.insertOrUpdateBranch(
      BranchesCompanion(
        id: Value(branch.id),
        name: Value(branch.name),
        address: Value(branch.address),
        city: Value(branch.city),
        isActive: Value(branch.isActive),
        createdAt: Value(branch.createdAt),
        updatedAt: Value(branch.updatedAt ?? DateTime.now()),
      ),
    );
  }

  @override
  Future<void> deleteBranch(String id) async {
    // Delete any mappings in warehouse_branches referencing this branch first
    try {
      await db.customStatement("DELETE FROM warehouse_branches WHERE branch_id = '${id.replaceAll("'", "''")}'");
    } catch (_) {}
    await (db.delete(db.branches)..where((t) => t.id.equals(id))).go();
  }
}
