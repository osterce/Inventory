import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/data/repository/sales_repository.dart';
import '../../../../core/domain/entities/sale.dart';

class GetSales {
  final SalesRepository repository;
  GetSales(this.repository);

  Future<Either<Failure, List<Sale>>> call() async {
    return await repository.getAllSales();
  }
}
