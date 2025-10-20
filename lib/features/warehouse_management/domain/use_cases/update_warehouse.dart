import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../repositories/warehouse_repository.dart';
import '../entities/warehouse.dart';

class UpdateWarehouse {
  final WarehouseRepository repository;
  UpdateWarehouse(this.repository);

  Future<Either<Failure, Warehouse>> call(Warehouse warehouse) async {
    return await repository.updateWarehouse(warehouse);
  }
}
