import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/data/repository/sales_repository.dart';

class DeleteSale {
  final SalesRepository repository;
  DeleteSale(this.repository);

  Future<Either<Failure, bool>> call(String id) async {
    return await repository.deleteSale(id);
  }
}
