import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../repositories/role_repository.dart';
import '../entities/role.dart';

class GetRoles {
  final RoleRepository repository;
  GetRoles(this.repository);

  Future<Either<Failure, List<Role>>> call() async {
    return await repository.getRoles();
  }
}
