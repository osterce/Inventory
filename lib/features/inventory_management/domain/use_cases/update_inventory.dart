import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/inventory_repository.dart';
import '../../../../core/error/failure.dart';

class UpdateInventory {
  final InventoryRepository repository;
  UpdateInventory(this.repository);

  Future<Either<Failure, bool>> call(dynamic i) async {
    await repository.init();
    return await repository.updateInventory(i);
  }
}
