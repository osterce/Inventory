import '../local/app_database.dart' show AppDatabase, Product;
import 'package:drift/drift.dart';
import '../local/daos.dart';

abstract class ProductsLocalDataSource {
  Future<List<Product>> getAllProducts();
  Stream<List<Product>> watchAllProducts();
  Future<void> insertOrUpdateProduct(Insertable<Product> p);
  Future<void> deleteProduct(String id);
}

class ProductsLocalDataSourceImpl implements ProductsLocalDataSource {
  final AppDatabase db;
  late final ProductsDao _dao;
  ProductsLocalDataSourceImpl(this.db) {
    _dao = ProductsDao(db);
  }

  @override
  Future<void> deleteProduct(String id) async {
    await (db.delete(db.products)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<List<Product>> getAllProducts() => _dao.getAllProducts();

  @override
  Stream<List<Product>> watchAllProducts() => _dao.watchAllProducts();

  @override
  Future<void> insertOrUpdateProduct(Insertable<Product> p) => _dao.insertOrUpdateProduct(p);
}
