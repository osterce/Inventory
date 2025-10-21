import 'inventory_local_data_source.dart';
import '../local/app_database.dart' show AppDatabase, InventoryData;
import 'package:drift/drift.dart';
import '../local/daos.dart';
import 'dart:developer' as developer;

class InventoryLocalDataSourceImpl implements InventoryLocalDataSource {
  final AppDatabase _db;
  late final InventoryDao _dao;
  InventoryLocalDataSourceImpl(this._db) {
    _dao = InventoryDao(_db);
  }

  @override
  Future<void> init() async {
    // Use DAO to ensure tables exist and perform seeding if necessary.
    final _ = _db.schemaVersion;
    return Future.value();
  }

  @override
  Future<List<InventoryData>> getAllInventory() => _dao.getAllInventory();
  @override
  Stream<List<InventoryData>> watchAllInventory() => _dao.watchAllInventory();
  @override
  Future<void> insertOrUpdateInventory(Insertable<InventoryData> i) => _dao.insertOrUpdateInventory(i);
  @override
  Future<void> deleteInventory(String id) async {
    try {
  await (_db.delete(_db.inventory)..where((t) => t.id.equals(id))).go();
    } catch (e, st) {
      developer.log('InventoryLocal: delete exception id=$id error=$e', name: 'inventory_local', error: e, stackTrace: st);
      rethrow;
    }
  }
}
