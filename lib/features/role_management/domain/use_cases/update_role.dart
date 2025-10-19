import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../repositories/role_repository.dart';
import '../entities/role.dart';

class UpdateRole {
  final RoleRepository repository;
  UpdateRole(this.repository);

  Future<Either<Failure, Role>> call(Role role) async {
    return await repository.updateRole(role);
  }
}
