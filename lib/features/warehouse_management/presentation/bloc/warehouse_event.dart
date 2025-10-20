import '../../domain/entities/warehouse.dart';

abstract class WarehouseEvent {}

class LoadWarehouses extends WarehouseEvent {
  final String? branchId;
  LoadWarehouses({this.branchId});
}

class CreateWarehouseEvent extends WarehouseEvent {
  final Warehouse warehouse;
  CreateWarehouseEvent(this.warehouse);
}

class UpdateWarehouseEvent extends WarehouseEvent {
  final Warehouse warehouse;
  UpdateWarehouseEvent(this.warehouse);
}

class DeleteWarehouseEvent extends WarehouseEvent {
  final String id;
  DeleteWarehouseEvent(this.id);
}
