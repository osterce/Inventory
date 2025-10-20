import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/create_employee.dart';
import '../../domain/use_cases/get_employees.dart';
import '../../domain/use_cases/update_employee.dart';
import '../../domain/use_cases/delete_employee.dart';

// Events
abstract class EmployeesEvent {}
class LoadEmployees extends EmployeesEvent {}
class CreateEmployeeEvent extends EmployeesEvent { final dynamic employee; CreateEmployeeEvent(this.employee); }
class UpdateEmployeeEvent extends EmployeesEvent { final dynamic employee; UpdateEmployeeEvent(this.employee); }
class DeleteEmployeeEvent extends EmployeesEvent { final String id; DeleteEmployeeEvent(this.id); }

// States
abstract class EmployeesState {}
class EmployeesInitial extends EmployeesState {}
class EmployeesLoading extends EmployeesState {}
class EmployeesLoaded extends EmployeesState { final List<dynamic> employees; EmployeesLoaded(this.employees); }
class EmployeesOperationSuccess extends EmployeesState {}
class EmployeesOperationFailure extends EmployeesState { final String message; EmployeesOperationFailure(this.message); }

class EmployeesBloc extends Bloc<EmployeesEvent, EmployeesState> {
  final CreateEmployee createEmployee;
  final GetEmployees getEmployees;
  final UpdateEmployee updateEmployee;
  final DeleteEmployee deleteEmployee;

  EmployeesBloc({required this.createEmployee, required this.getEmployees, required this.updateEmployee, required this.deleteEmployee}) : super(EmployeesInitial()) {
    on<LoadEmployees>(_onLoad);
    on<CreateEmployeeEvent>(_onCreate);
    on<UpdateEmployeeEvent>(_onUpdate);
    on<DeleteEmployeeEvent>(_onDelete);
  }

  Future<void> _onLoad(LoadEmployees event, Emitter<EmployeesState> emit) async {
    emit(EmployeesLoading());
    final res = await getEmployees();
    res.fold((f) => emit(EmployeesOperationFailure((f as dynamic).message)), (list) => emit(EmployeesLoaded(list)));
  }

  Future<void> _onCreate(CreateEmployeeEvent event, Emitter<EmployeesState> emit) async {
    emit(EmployeesLoading());
    final res = await createEmployee(event.employee);
    res.fold((f) => emit(EmployeesOperationFailure((f as dynamic).message)), (_) => emit(EmployeesOperationSuccess()));
  }

  Future<void> _onUpdate(UpdateEmployeeEvent event, Emitter<EmployeesState> emit) async {
    emit(EmployeesLoading());
    final res = await updateEmployee(event.employee);
    res.fold((f) => emit(EmployeesOperationFailure((f as dynamic).message)), (_) => emit(EmployeesOperationSuccess()));
  }

  Future<void> _onDelete(DeleteEmployeeEvent event, Emitter<EmployeesState> emit) async {
    emit(EmployeesLoading());
    final res = await deleteEmployee(event.id);
    res.fold((f) => emit(EmployeesOperationFailure((f as dynamic).message)), (_) => emit(EmployeesOperationSuccess()));
  }
}
