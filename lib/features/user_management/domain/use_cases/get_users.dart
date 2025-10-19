import 'package:dartz/dartz.dart';
import '../../domain/repositories/user_repository.dart';
import '../../../../core/error/failure.dart';
import '../entities/user.dart';

class GetUsers {
  final UserRepository repository;
  GetUsers(this.repository);

  Future<Either<Failure, List<User>>> call({String? roleId, String? branchId}) async {
    return await repository.getUsers(roleId: roleId, branchId: branchId);
  }
}
