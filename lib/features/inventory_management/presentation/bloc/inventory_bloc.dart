import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/create_inventory.dart';
import '../../domain/use_cases/get_inventory.dart';
import '../../domain/use_cases/update_inventory.dart';
import '../../domain/use_cases/delete_inventory.dart';

// Events
abstract class InventoryEvent {}
class LoadInventory extends InventoryEvent {}
class CreateInventoryEvent extends InventoryEvent { final dynamic item; CreateInventoryEvent(this.item); }
class UpdateInventoryEvent extends InventoryEvent { final dynamic item; UpdateInventoryEvent(this.item); }
class DeleteInventoryEvent extends InventoryEvent { final String id; DeleteInventoryEvent(this.id); }

// States
abstract class InventoryState {}
class InventoryInitial extends InventoryState {}
class InventoryLoading extends InventoryState {}
class InventoryLoaded extends InventoryState { final List<dynamic> items; InventoryLoaded(this.items); }
class InventoryOperationSuccess extends InventoryState {}
class InventoryOperationFailure extends InventoryState { final String message; InventoryOperationFailure(this.message); }

class InventoryBloc extends Bloc<InventoryEvent, InventoryState> {
  final CreateInventory createInventory;
  final GetInventory getInventory;
  final UpdateInventory updateInventory;
  final DeleteInventory deleteInventory;

  InventoryBloc({required this.createInventory, required this.getInventory, required this.updateInventory, required this.deleteInventory}) : super(InventoryInitial()) {
    on<LoadInventory>(_onLoad);
    on<CreateInventoryEvent>(_onCreate);
    on<UpdateInventoryEvent>(_onUpdate);
    on<DeleteInventoryEvent>(_onDelete);
  }

  Future<void> _onLoad(LoadInventory event, Emitter<InventoryState> emit) async {
    emit(InventoryLoading());
    final res = await getInventory();
    res.fold((f) => emit(InventoryOperationFailure((f as dynamic).message)), (list) => emit(InventoryLoaded(list)));
  }

  Future<void> _onCreate(CreateInventoryEvent event, Emitter<InventoryState> emit) async {
    emit(InventoryLoading());
    final res = await createInventory(event.item);
    res.fold((f) => emit(InventoryOperationFailure((f as dynamic).message)), (_) => emit(InventoryOperationSuccess()));
  }

  Future<void> _onUpdate(UpdateInventoryEvent event, Emitter<InventoryState> emit) async {
    emit(InventoryLoading());
    final res = await updateInventory(event.item);
    res.fold((f) => emit(InventoryOperationFailure((f as dynamic).message)), (_) => emit(InventoryOperationSuccess()));
  }

  Future<void> _onDelete(DeleteInventoryEvent event, Emitter<InventoryState> emit) async {
    emit(InventoryLoading());
    final res = await deleteInventory(event.id);
    res.fold((f) {
      emit(InventoryOperationFailure((f as dynamic).message));
    }, (_) {
      emit(InventoryOperationSuccess());
    });
  }
}
