import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/products_repository.dart';

class UpdateProduct {
  final ProductsRepository repository;
  UpdateProduct(this.repository);

  Future<Either<dynamic, bool>> call(dynamic p) async {
    await repository.init();
    return await repository.updateProduct(p);
  }
}
