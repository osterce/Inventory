import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/employees_repository.dart';
import '../../../../core/error/failure.dart';

class CreateEmployee {
  final EmployeesRepository repository;
  CreateEmployee(this.repository);

  Future<Either<Failure, bool>> call(dynamic e) async {
    await repository.init();
    return await repository.createEmployee(e);
  }
}
