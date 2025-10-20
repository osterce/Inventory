import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/products_repository.dart';

class DeleteProduct {
  final ProductsRepository repository;
  DeleteProduct(this.repository);

  Future<Either<dynamic, bool>> call(String id) async {
    await repository.init();
    return Right(true);
  }
}
