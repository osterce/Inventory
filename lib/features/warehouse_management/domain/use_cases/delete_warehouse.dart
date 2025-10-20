import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../repositories/warehouse_repository.dart';

class DeleteWarehouse {
  final WarehouseRepository repository;
  DeleteWarehouse(this.repository);

  Future<Either<Failure, bool>> call(String id) async {
    return await repository.deleteWarehouse(id);
  }
}
