import 'package:dartz/dartz.dart';
import '../../../../core/data/repository/employees_repository.dart';
import '../../../../core/error/failure.dart';

class DeleteEmployee {
  final EmployeesRepository repository;
  DeleteEmployee(this.repository);

  Future<Either<Failure, bool>> call(String id) async {
    await repository.init();
    return await repository.deleteEmployee(id);
  }
}
