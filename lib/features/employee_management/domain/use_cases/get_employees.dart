import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/employees_repository.dart';
import '../../../../core/error/failure.dart';

class GetEmployees {
  final EmployeesRepository repository;
  GetEmployees(this.repository);

  Future<Either<Failure, List<dynamic>>> call() async {
    await repository.init();
    final res = await repository.getAllEmployees();
    return res.fold((l) => Left(l), (r) => Right(r));
  }
}
