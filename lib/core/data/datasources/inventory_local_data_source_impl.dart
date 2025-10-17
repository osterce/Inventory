import 'inventory_local_data_source.dart';
import '../local/app_database.dart';

class InventoryLocalDataSourceImpl implements InventoryLocalDataSource {
  final AppDatabase _db;
  InventoryLocalDataSourceImpl(this._db);

  @override
  Future<void> init() async {
    // Placeholder: run migrations or initial data seeding if needed.
    // Use _db to avoid unused-field warnings.
    final _ = _db.schemaVersion;
    return Future.value();
  }
}
