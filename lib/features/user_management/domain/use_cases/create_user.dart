import 'package:dartz/dartz.dart';
import '../repositories/user_repository.dart';
import '../../../../core/error/failure.dart';
import '../entities/user.dart';

class CreateUser {
  final UserRepository repository;
  CreateUser(this.repository);

  Future<Either<Failure, User>> call(User user, {String? password}) async {
    return await repository.createUser(user, password: password);
  }
}
