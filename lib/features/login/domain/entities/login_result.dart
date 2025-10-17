enum AuthMode { online, offline }

class LoginResult {
  final bool success;
  final AuthMode? mode;
  final String? message;

  LoginResult({required this.success, this.mode, this.message});
}
