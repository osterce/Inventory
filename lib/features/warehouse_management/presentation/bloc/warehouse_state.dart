import '../../domain/entities/warehouse.dart';

abstract class WarehouseState {}

class WarehouseInitial extends WarehouseState {}
class WarehouseLoading extends WarehouseState {}
class WarehouseLoaded extends WarehouseState {
  final List<Warehouse> warehouses;
  WarehouseLoaded(this.warehouses);
}

class WarehouseOperationSuccess extends WarehouseState {}
class WarehouseOperationFailure extends WarehouseState {
  final String message;
  WarehouseOperationFailure(this.message);
}
