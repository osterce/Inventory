import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/use_cases/create_sale.dart';
import '../../domain/use_cases/get_sales.dart';
import '../../domain/use_cases/update_sale.dart';
import '../../domain/use_cases/delete_sale.dart';
import '../../../../core/domain/entities/sale.dart';

// Events
abstract class SalesEvent {}
class LoadSales extends SalesEvent {}
class CreateSaleEvent extends SalesEvent { final Sale sale; CreateSaleEvent(this.sale); }
class UpdateSaleEvent extends SalesEvent { final Sale sale; UpdateSaleEvent(this.sale); }
class DeleteSaleEvent extends SalesEvent { final String id; DeleteSaleEvent(this.id); }

// States
abstract class SalesState {}
class SalesInitial extends SalesState {}
class SalesLoading extends SalesState {}
class SalesLoaded extends SalesState { final List<Sale> items; SalesLoaded(this.items); }
class SalesOperationSuccess extends SalesState {}
class SalesOperationFailure extends SalesState { final String message; SalesOperationFailure(this.message); }

class SalesBloc extends Bloc<SalesEvent, SalesState> {
  final CreateSale createSale;
  final GetSales getSales;
  final UpdateSale updateSale;
  final DeleteSale deleteSale;

  SalesBloc({required this.createSale, required this.getSales, required this.updateSale, required this.deleteSale}) : super(SalesInitial()) {
    on<LoadSales>(_onLoad);
    on<CreateSaleEvent>(_onCreate);
    on<UpdateSaleEvent>(_onUpdate);
    on<DeleteSaleEvent>(_onDelete);
  }

  Future<void> _onLoad(LoadSales event, Emitter<SalesState> emit) async {
    emit(SalesLoading());
    final res = await getSales();
    res.fold((f) => emit(SalesOperationFailure((f as dynamic).message)), (list) => emit(SalesLoaded(list)));
  }

  Future<void> _onCreate(CreateSaleEvent event, Emitter<SalesState> emit) async {
    emit(SalesLoading());
    final res = await createSale(event.sale);
    res.fold((f) => emit(SalesOperationFailure((f as dynamic).message)), (_) => emit(SalesOperationSuccess()));
  }

  Future<void> _onUpdate(UpdateSaleEvent event, Emitter<SalesState> emit) async {
    emit(SalesLoading());
    final res = await updateSale(event.sale);
    res.fold((f) => emit(SalesOperationFailure((f as dynamic).message)), (_) => emit(SalesOperationSuccess()));
  }

  Future<void> _onDelete(DeleteSaleEvent event, Emitter<SalesState> emit) async {
    emit(SalesLoading());
    final res = await deleteSale(event.id);
    res.fold((f) {
      emit(SalesOperationFailure((f as dynamic).message));
    }, (_) {
      emit(SalesOperationSuccess());
    });
  }
}
