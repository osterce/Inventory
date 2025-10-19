import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/use_cases/logout_user.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final LogoutUser logoutUser;
  AuthBloc(this.logoutUser) : super(AuthAuthenticated()) {
    on<LogoutRequested>(_onLogoutRequested);
  }

  Future<void> _onLogoutRequested(LogoutRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    await logoutUser();
    if (emit.isDone) return;
    emit(AuthUnauthenticated());
  }
}
