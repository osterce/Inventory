import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../entities/role.dart';

abstract class RoleRepository {
  Future<Either<Failure, Role>> createRole(Role role);
  Future<Either<Failure, List<Role>>> getRoles();
  Future<Either<Failure, Role>> updateRole(Role role);
  Future<Either<Failure, void>> deleteRole(String id);
}
