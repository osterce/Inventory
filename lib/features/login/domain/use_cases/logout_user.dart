import '../../data/repository/login_repository.dart';

class LogoutUser {
  final LoginRepository repo;
  LogoutUser(this.repo);

  Future<void> call() async {
    await repo.logout();
  }
}
