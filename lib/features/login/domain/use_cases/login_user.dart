import '../../data/repository/login_repository.dart';
import '../entities/login_result.dart';

class LoginUser {
  final LoginRepository repository;
  LoginUser(this.repository);

  Future<LoginResult> call(String email, String password) async {
    return await repository.login(email, password);
  }
}
