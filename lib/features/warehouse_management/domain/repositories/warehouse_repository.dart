import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../entities/warehouse.dart';

abstract class WarehouseRepository {
  Future<Either<Failure, Warehouse>> createWarehouse(Warehouse warehouse);
  Future<Either<Failure, List<Warehouse>>> getWarehouses({String? branchId});
  Future<Either<Failure, Warehouse>> updateWarehouse(Warehouse warehouse);
  Future<Either<Failure, bool>> deleteWarehouse(String id);
}
