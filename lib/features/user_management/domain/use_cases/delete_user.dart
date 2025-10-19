import 'package:dartz/dartz.dart';
import '../../domain/repositories/user_repository.dart';
import '../../../../core/error/failure.dart';

class DeleteUser {
  final UserRepository repository;
  DeleteUser(this.repository);

  Future<Either<Failure, Unit>> call(String userId) async {
    return await repository.deleteUser(userId);
  }
}
