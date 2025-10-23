import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/data/local/app_database.dart';
import '../../../../di.dart';
import '../../../warehouse_management/domain/use_cases/get_warehouses.dart';
import '../../../product_management/domain/use_cases/get_products.dart';
import '../../../inventory_management/domain/use_cases/get_inventory.dart';
import '../../../../features/login/data/datasources/login_local_data_source.dart';

class InitializeNewSaleResult {
  final String userId;
  final String branchId;
  final List<dynamic> warehouses;
  final List<dynamic> products;
  final Set<String> availableProductIds;

  InitializeNewSaleResult({required this.userId, required this.branchId, required this.warehouses, required this.products, required this.availableProductIds});
}

class InitializeNewSale {
  InitializeNewSale();

  /// Attempts to assemble initial data for a new Sale: the authenticated user id,
  /// the user's branch, enabled warehouses for that branch and products available
  /// in those warehouses (with positive stock).
  Future<Either<Failure, InitializeNewSaleResult>> call() async {
    try {
      final db = sl.get<AppDatabase>();
      final loginLocal = sl.get<LoginLocalDataSource>();

      String? userId = await loginLocal.getCachedUserId();
      // Ensure we have a local user id; if not, fallback to the first local user
      if (userId == null) {
        final users = await db.getAllUsers();
        if (users.isNotEmpty) userId = users.first.id;
      }

      if (userId == null) {
        return Left(Failure('No authenticated user found'));
      }

      // Look up the branch mapping from the user_branches table. The drift
      // generated User data-class does not include a branchId, so we must use
      // the mapping table to determine the user's branch.
      final userBranches = await db.getAllUserBranches();
      final mapping = userBranches.firstWhere(
        (ub) => ub.userId == userId,
        orElse: () => UserBranche(userId: '', branchId: ''),
      );
      if (mapping.userId.isEmpty) {
        return Left(Failure('Authenticated user has no branch assigned'));
      }
      final branchId = mapping.branchId;

      // Get warehouses for branch
      final whRes = await sl.get<GetWarehouses>().call(branchId: branchId);
      List<dynamic> warehouses = [];
      whRes.fold((f) => warehouses = [], (ws) => warehouses = ws);

      // Get all products (we will filter by availability)
      final prodRes = await sl.get<GetProducts>().call();
      List<dynamic> products = [];
      prodRes.fold((f) => products = [], (ps) => products = ps);

      // Get inventory and compute available product ids for the warehouses
      final invRes = await sl.get<GetInventory>().call();
      final availableProductIds = <String>{};
      invRes.fold((f) => {}, (invList) {
        final whIds = warehouses.map((w) => w is Map ? (w['id']?.toString() ?? '') : ((w.id as String?) ?? '')).where((id) => id.isNotEmpty).toSet();
        for (final inv in invList) {
          // inventory item shape depends on domain; we try to access properties loosely
          final wid = inv is Map ? (inv['warehouse_id']?.toString() ?? '') : ((inv.warehouseId as String?) ?? '');
          final qty = inv is Map ? (inv['quantity'] as int? ?? 0) : (inv.quantity ?? 0);
          final pid = inv is Map ? (inv['product_id']?.toString() ?? '') : ((inv.productId as String?) ?? '');
          if (qty > 0 && whIds.contains(wid) && pid.isNotEmpty) availableProductIds.add(pid);
        }
      });

      // Filter products by availableProductIds (if empty we leave products as-is)
      List<dynamic> filteredProducts;
      if (availableProductIds.isEmpty) {
        filteredProducts = products;
      } else {
        filteredProducts = products.where((p) {
          final pid = p is Map ? (p['id']?.toString() ?? '') : ((p.id as String?) ?? '');
          return pid.isNotEmpty && availableProductIds.contains(pid);
        }).toList();
      }

      return Right(InitializeNewSaleResult(userId: userId, branchId: branchId, warehouses: warehouses, products: filteredProducts, availableProductIds: availableProductIds));
    } catch (e) {
      return Left(Failure(e.toString()));
    }
  }
}
