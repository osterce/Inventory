import '../../domain/entities/user.dart';

abstract class LoginRepositoryImpl {
  Future<User?> login(String email, String password);
}
