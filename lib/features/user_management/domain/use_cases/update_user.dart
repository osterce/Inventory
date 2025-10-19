import 'package:dartz/dartz.dart';
import '../../domain/repositories/user_repository.dart';
import '../../../../core/error/failure.dart';
import '../entities/user.dart';

class UpdateUser {
  final UserRepository repository;
  UpdateUser(this.repository);

  Future<Either<Failure, User>> call(User user) async {
    return await repository.updateUser(user);
  }
}
