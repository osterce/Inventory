import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/inventory_repository.dart';
import '../../../../core/error/failure.dart';

class CreateInventory {
  final InventoryRepository repository;
  CreateInventory(this.repository);

  Future<Either<Failure, bool>> call(dynamic i) async {
    await repository.init();
    return await repository.createInventory(i);
  }
}
