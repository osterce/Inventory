import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/warehouse.dart' as domain;
import '../../domain/use_cases/create_warehouse.dart';
import '../../domain/use_cases/get_warehouses.dart';
import '../../domain/use_cases/update_warehouse.dart';
import '../../domain/use_cases/delete_warehouse.dart';
import 'warehouse_event.dart';
import 'warehouse_state.dart';

class WarehouseBloc extends Bloc<WarehouseEvent, WarehouseState> {
  final CreateWarehouse createWarehouse;
  final GetWarehouses getWarehouses;
  final UpdateWarehouse updateWarehouse;
  final DeleteWarehouse deleteWarehouse;

  WarehouseBloc({required this.createWarehouse, required this.getWarehouses, required this.updateWarehouse, required this.deleteWarehouse}) : super(WarehouseInitial()) {
    on<LoadWarehouses>(_onLoad);
    on<CreateWarehouseEvent>(_onCreate);
    on<UpdateWarehouseEvent>(_onUpdate);
    on<DeleteWarehouseEvent>(_onDelete);
  }

  Future<void> _onLoad(LoadWarehouses event, Emitter<WarehouseState> emit) async {
    emit(WarehouseLoading());
    final res = await getWarehouses.call(branchId: event.branchId);
    if (res.isLeft()) {
      final f = res.swap().getOrElse(() => Failure('Unknown'));
      emit(WarehouseOperationFailure(f.message));
      return;
    }
    final list = res.getOrElse(() => <domain.Warehouse>[]);
    emit(WarehouseLoaded(list));
  }

  Future<void> _onCreate(CreateWarehouseEvent event, Emitter<WarehouseState> emit) async {
    emit(WarehouseLoading());
    final res = await createWarehouse.call(event.warehouse);
    if (res.isLeft()) {
      final f = res.swap().getOrElse(() => Failure('Unknown'));
      emit(WarehouseOperationFailure(f.message));
      return;
    }
    emit(WarehouseOperationSuccess());
    final r = await getWarehouses.call();
    if (r.isLeft()) {
      final f = r.swap().getOrElse(() => Failure('Unknown'));
      emit(WarehouseOperationFailure(f.message));
      return;
    }
    final list = r.getOrElse(() => <domain.Warehouse>[]);
    emit(WarehouseLoaded(list));
  }

  Future<void> _onUpdate(UpdateWarehouseEvent event, Emitter<WarehouseState> emit) async {
    emit(WarehouseLoading());
    final res = await updateWarehouse.call(event.warehouse);
    if (res.isLeft()) {
      final f = res.swap().getOrElse(() => Failure('Unknown'));
      emit(WarehouseOperationFailure(f.message));
      return;
    }
    emit(WarehouseOperationSuccess());
    final r = await getWarehouses.call();
    if (r.isLeft()) {
      final f = r.swap().getOrElse(() => Failure('Unknown'));
      emit(WarehouseOperationFailure(f.message));
      return;
    }
    final list = r.getOrElse(() => <domain.Warehouse>[]);
    emit(WarehouseLoaded(list));
  }

  Future<void> _onDelete(DeleteWarehouseEvent event, Emitter<WarehouseState> emit) async {
    emit(WarehouseLoading());
    final res = await deleteWarehouse.call(event.id);
    if (res.isLeft()) {
      final f = res.swap().getOrElse(() => Failure('Unknown'));
      emit(WarehouseOperationFailure(f.message));
      return;
    }
    emit(WarehouseOperationSuccess());
    final r = await getWarehouses.call();
    if (r.isLeft()) {
      final f = r.swap().getOrElse(() => Failure('Unknown'));
      emit(WarehouseOperationFailure(f.message));
      return;
    }
    final list = r.getOrElse(() => <domain.Warehouse>[]);
    emit(WarehouseLoaded(list));
  }
}
