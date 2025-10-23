import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/data/repository/sales_repository.dart';
import '../../../../core/domain/entities/sale.dart';

class CreateSale {
  final SalesRepository repository;
  CreateSale(this.repository);

  Future<Either<Failure, bool>> call(Sale s) async {
    return await repository.createSale(s);
  }
}
