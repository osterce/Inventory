import 'package:dartz/dartz.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/user.dart';

abstract class UserRepository {
  Future<Either<Failure, User>> createUser(User user, {String? password});
  Future<Either<Failure, List<User>>> getUsers({String? roleId, String? branchId});
  Future<Either<Failure, User>> updateUser(User user);
  Future<Either<Failure, Unit>> deleteUser(String userId);
}
