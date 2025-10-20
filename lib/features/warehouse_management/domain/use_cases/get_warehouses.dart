import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../repositories/warehouse_repository.dart';
import '../entities/warehouse.dart';

class GetWarehouses {
  final WarehouseRepository repository;
  GetWarehouses(this.repository);

  Future<Either<Failure, List<Warehouse>>> call({String? branchId}) async {
    return await repository.getWarehouses(branchId: branchId);
  }
}
