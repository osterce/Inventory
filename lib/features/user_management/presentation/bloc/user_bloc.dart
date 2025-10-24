import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../domain/entities/user.dart';
import '../../domain/use_cases/create_user.dart';
import '../../domain/use_cases/get_users.dart';
import '../../domain/use_cases/update_user.dart';
import '../../domain/use_cases/delete_user.dart';
// failure type used via message access below
// developer logs removed

// Events
abstract class UserEvent {}
class LoadUsers extends UserEvent {
  final String? roleId;
  final String? branchId;
  LoadUsers({this.roleId, this.branchId});
}
class CreateUserEvent extends UserEvent {
  final User user;
  final String? password;
  CreateUserEvent(this.user, {this.password});
}
class UpdateUserEvent extends UserEvent {
  final User user;
  UpdateUserEvent(this.user);
}
class DeleteUserEvent extends UserEvent {
  final String userId;
  DeleteUserEvent(this.userId);
}

// States
abstract class UserState {}
class UserInitial extends UserState {}
class UserLoading extends UserState {}
class UsersLoaded extends UserState {
  final List<User> users;
  UsersLoaded(this.users);
}
class UserOperationSuccess extends UserState {}
class UserOperationFailure extends UserState {
  final String message;
  UserOperationFailure(this.message);
}

class UserBloc extends Bloc<UserEvent, UserState> {
  final CreateUser createUser;
  final GetUsers getUsers;
  final UpdateUser updateUser;
  final DeleteUser deleteUser;

  UserBloc({required this.createUser, required this.getUsers, required this.updateUser, required this.deleteUser}) : super(UserInitial()) {
    on<LoadUsers>(_onLoadUsers);
    on<CreateUserEvent>(_onCreateUser);
    on<UpdateUserEvent>(_onUpdateUser);
    on<DeleteUserEvent>(_onDeleteUser);
  }

  Future<void> _onLoadUsers(LoadUsers event, Emitter<UserState> emit) async {
    emit(UserLoading());
    final res = await getUsers(roleId: event.roleId, branchId: event.branchId);
    if (emit.isDone) return;
    res.fold((f) => emit(UserOperationFailure((f as dynamic).message)), (users) {
    emit(UsersLoaded(users));
  });
  }

  Future<void> _onCreateUser(CreateUserEvent event, Emitter<UserState> emit) async {

  emit(UserLoading());
  final res = await createUser(event.user, password: event.password);
    if (emit.isDone) return;
    res.fold((f) {
  final msg = (f as dynamic).message;
      emit(UserOperationFailure(msg));
    }, (_) {
      emit(UserOperationSuccess());
    });
  }

  Future<void> _onUpdateUser(UpdateUserEvent event, Emitter<UserState> emit) async {

  emit(UserLoading());

    final res = await updateUser(event.user);
  // update result inspected
    if (emit.isDone) return;
    if (res.isLeft()) {
      final f = res.swap().getOrElse(() => Failure('Unknown'));
  final msg = (f as dynamic).message;

      emit(UserOperationFailure(msg));
      return;
    }

  // update succeeded
    emit(UserOperationSuccess());
    // reload list so UI shows updated values
    final r = await getUsers();
    if (emit.isDone) return;
    r.fold((f) => emit(UserOperationFailure((f as dynamic).message)), (users) {
      emit(UsersLoaded(users));
    });
  }

  Future<void> _onDeleteUser(DeleteUserEvent event, Emitter<UserState> emit) async {
  emit(UserLoading());
    final res = await deleteUser(event.userId);
    if (emit.isDone) return;
  res.fold((f) => emit(UserOperationFailure((f as dynamic).message)), (_) => emit(UserOperationSuccess()));
  }
}
