import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../repositories/role_repository.dart';
import '../entities/role.dart';

class CreateRole {
  final RoleRepository repository;
  CreateRole(this.repository);

  Future<Either<Failure, Role>> call(Role role) async {
    return await repository.createRole(role);
  }
}
