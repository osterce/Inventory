import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/data/repository/sales_repository.dart';
import '../../../../core/domain/entities/sale.dart';

class UpdateSale {
  final SalesRepository repository;
  UpdateSale(this.repository);

  Future<Either<Failure, bool>> call(Sale s) async {
    return await repository.updateSale(s);
  }
}
