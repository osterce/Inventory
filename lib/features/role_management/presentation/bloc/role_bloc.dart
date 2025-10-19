import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import '../../domain/entities/role.dart';
import '../../domain/use_cases/create_role.dart';
import '../../domain/use_cases/get_roles.dart';
import '../../domain/use_cases/update_role.dart';
import '../../domain/use_cases/delete_role.dart';

abstract class RoleEvent {}
class LoadRoles extends RoleEvent {}
class CreateRoleEvent extends RoleEvent { final Role role; CreateRoleEvent(this.role); }
class UpdateRoleEvent extends RoleEvent { final Role role; UpdateRoleEvent(this.role); }
class DeleteRoleEvent extends RoleEvent { final String id; DeleteRoleEvent(this.id); }

abstract class RoleState {}
class RoleInitial extends RoleState {}
class RoleLoading extends RoleState {}
class RolesLoaded extends RoleState { final List<Role> roles; RolesLoaded(this.roles); }
class RoleOperationSuccess extends RoleState {}
class RoleOperationFailure extends RoleState { final String message; RoleOperationFailure(this.message); }

class RoleBloc extends Bloc<RoleEvent, RoleState> {
  final CreateRole createRole;
  final GetRoles getRoles;
  final UpdateRole updateRole;
  final DeleteRole deleteRole;

  RoleBloc({required this.createRole, required this.getRoles, required this.updateRole, required this.deleteRole}) : super(RoleInitial()) {
    on<LoadRoles>(_onLoadRoles);
    on<CreateRoleEvent>(_onCreateRole);
    on<UpdateRoleEvent>(_onUpdateRole);
    on<DeleteRoleEvent>(_onDeleteRole);
  }

  Future<void> _onLoadRoles(LoadRoles event, Emitter<RoleState> emit) async {
    emit(RoleLoading());
    final res = await getRoles();
    if (emit.isDone) return;
    res.fold((f) => emit(RoleOperationFailure((f as dynamic).message)), (roles) => emit(RolesLoaded(roles)));
  }

  Future<void> _onCreateRole(CreateRoleEvent event, Emitter<RoleState> emit) async {
    if (kDebugMode) developer.log('CreateRoleEvent ${event.role.name}');
    emit(RoleLoading());
    final res = await createRole(event.role);
    if (emit.isDone) return;
    res.fold((f) => emit(RoleOperationFailure((f as dynamic).message)), (_) => emit(RoleOperationSuccess()));
  }

  Future<void> _onUpdateRole(UpdateRoleEvent event, Emitter<RoleState> emit) async {
    if (kDebugMode) developer.log('RoleBloc: _onUpdateRole id=${event.role.id} isActive=${event.role.isActive}');
    emit(RoleLoading());
    final res = await updateRole(event.role);
    if (emit.isDone) return;
    res.fold((f) {
      if (kDebugMode) developer.log('RoleBloc: update failed id=${event.role.id} msg=${(f as dynamic).message}');
      emit(RoleOperationFailure((f as dynamic).message));
    }, (_) {
      if (kDebugMode) developer.log('RoleBloc: update succeeded id=${event.role.id}');
      emit(RoleOperationSuccess());
    });
  }

  Future<void> _onDeleteRole(DeleteRoleEvent event, Emitter<RoleState> emit) async {
    emit(RoleLoading());
    final res = await deleteRole(event.id);
    if (emit.isDone) return;
    res.fold((f) => emit(RoleOperationFailure((f as dynamic).message)), (_) => emit(RoleOperationSuccess()));
  }
}
