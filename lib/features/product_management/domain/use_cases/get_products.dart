import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/products_repository.dart';

class GetProducts {
  final ProductsRepository repository;
  GetProducts(this.repository);

  Future<Either<dynamic, List<dynamic>>> call() async {
    await repository.init();
    return await repository.getAllProducts();
  }
}
