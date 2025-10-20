import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/inventory_repository.dart';
import '../../../../core/error/failure.dart';

class GetInventory {
  final InventoryRepository repository;
  GetInventory(this.repository);

  Future<Either<Failure, List<dynamic>>> call() async {
    await repository.init();
    final res = await repository.getAllInventory();
    return res.fold((l) => Left(l), (r) => Right(r));
  }
}
