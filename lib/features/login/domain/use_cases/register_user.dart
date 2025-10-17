import '../../data/repository/login_repository.dart';
import '../entities/login_result.dart';

class RegisterUser {
  final LoginRepository repository;
  RegisterUser(this.repository);

  Future<LoginResult> call(String email, String password) async {
    return await repository.register(email, password);
  }
}
