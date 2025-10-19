import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../repositories/role_repository.dart';

class DeleteRole {
  final RoleRepository repository;
  DeleteRole(this.repository);

  Future<Either<Failure, void>> call(String id) async {
    return await repository.deleteRole(id);
  }
}
