import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/products_repository.dart';

class CreateProduct {
  final ProductsRepository repository;
  CreateProduct(this.repository);

  Future<Either<dynamic, bool>> call(dynamic p) async {
    await repository.init();
    return await repository.createProduct(p);
  }
}
