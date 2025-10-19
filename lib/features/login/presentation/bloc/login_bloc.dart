import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/login_user.dart';
import '../../domain/entities/login_result.dart';

// Events
abstract class LoginEvent {}
class LoginSubmitted extends LoginEvent {
	final String email;
	final String password;
	LoginSubmitted(this.email, this.password);
}

// States
abstract class LoginState {}
class LoginInitial extends LoginState {}
class LoginLoading extends LoginState {}
class LoginSuccess extends LoginState {
	final AuthMode? mode;
	LoginSuccess({this.mode});
}
class LoginFailure extends LoginState {
	final String message;
	LoginFailure(this.message);
}

class LoginBloc extends Bloc<LoginEvent, LoginState> {
	final LoginUser loginUser;
	LoginBloc(this.loginUser) : super(LoginInitial()) {
		on<LoginSubmitted>(_onLoginSubmitted);
	}

	Future<void> _onLoginSubmitted(
		LoginSubmitted event,
		Emitter<LoginState> emit,
	) async {
		emit(LoginLoading());
		try {
			final result = await loginUser(event.email, event.password);
			if (emit.isDone) return;
			if (result.success) {
				emit(LoginSuccess(mode: result.mode));
			} else {
				emit(LoginFailure(result.message ?? 'Invalid credentials'));
			}
		} catch (e) {
			emit(LoginFailure(e.toString()));
		}
	}
}
