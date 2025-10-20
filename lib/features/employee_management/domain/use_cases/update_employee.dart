import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/employees_repository.dart';
import '../../../../core/error/failure.dart';

class UpdateEmployee {
  final EmployeesRepository repository;
  UpdateEmployee(this.repository);

  Future<Either<Failure, bool>> call(dynamic e) async {
    await repository.init();
    return await repository.updateEmployee(e);
  }
}
