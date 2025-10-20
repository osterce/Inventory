import 'package:flutter_bloc/flutter_bloc.dart';
// logging removed

import '../../domain/use_cases/register_user.dart';

// Events
abstract class RegisterEvent {}
class RegisterSubmitted extends RegisterEvent {
  final String email;
  final String password;
  RegisterSubmitted(this.email, this.password);
}

// States
abstract class RegisterState {}
class RegisterInitial extends RegisterState {}
class RegisterLoading extends RegisterState {}
class RegisterSuccess extends RegisterState {}
class RegisterFailure extends RegisterState {
  final String message;
  RegisterFailure(this.message);
}

class RegisterBloc extends Bloc<RegisterEvent, RegisterState> {
  final RegisterUser registerUser;
  RegisterBloc(this.registerUser) : super(RegisterInitial()) {
    on<RegisterSubmitted>(_onRegisterSubmitted);
  }

  Future<void> _onRegisterSubmitted(RegisterSubmitted event, Emitter<RegisterState> emit) async {
    emit(RegisterLoading());
  // register submitted
    try {
      final result = await registerUser(event.email, event.password);
      if (emit.isDone) return;
  // register usecase result processed
      if (result.success) {
        emit(RegisterSuccess());
      } else {
        emit(RegisterFailure(result.message ?? 'Registration failed'));
      }
    } catch (e) {
      emit(RegisterFailure(e.toString()));
    }
  }
}
