import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/use_cases/create_product.dart';
import '../../domain/use_cases/get_products.dart';
import '../../domain/use_cases/update_product.dart';
import '../../domain/use_cases/delete_product.dart';

// Events
abstract class ProductEvent {}
class LoadProducts extends ProductEvent {}
class CreateProductEvent extends ProductEvent { final dynamic product; CreateProductEvent(this.product); }
class UpdateProductEvent extends ProductEvent { final dynamic product; UpdateProductEvent(this.product); }
class DeleteProductEvent extends ProductEvent { final String id; DeleteProductEvent(this.id); }

// States
abstract class ProductState {}
class ProductInitial extends ProductState {}
class ProductLoading extends ProductState {}
class ProductLoaded extends ProductState { final List<dynamic> products; ProductLoaded(this.products); }
class ProductOperationSuccess extends ProductState {}
class ProductOperationFailure extends ProductState { final String message; ProductOperationFailure(this.message); }

class ProductBloc extends Bloc<ProductEvent, ProductState> {
  final CreateProduct createProduct;
  final GetProducts getProducts;
  final UpdateProduct updateProduct;
  final DeleteProduct deleteProduct;

  ProductBloc({required this.createProduct, required this.getProducts, required this.updateProduct, required this.deleteProduct}) : super(ProductInitial()) {
    on<LoadProducts>(_onLoad);
    on<CreateProductEvent>(_onCreate);
    on<UpdateProductEvent>(_onUpdate);
    on<DeleteProductEvent>(_onDelete);
  }

  Future<void> _onLoad(LoadProducts event, Emitter<ProductState> emit) async {
    emit(ProductLoading());
    final res = await getProducts();
    res.fold((f) => emit(ProductOperationFailure((f as dynamic).message ?? f.toString())), (list) => emit(ProductLoaded(list)));
  }

  Future<void> _onCreate(CreateProductEvent event, Emitter<ProductState> emit) async {
    emit(ProductLoading());
    final res = await createProduct(event.product);
    res.fold((f) => emit(ProductOperationFailure((f as dynamic).message ?? f.toString())), (_) => emit(ProductOperationSuccess()));
  }

  Future<void> _onUpdate(UpdateProductEvent event, Emitter<ProductState> emit) async {
    emit(ProductLoading());
    final res = await updateProduct(event.product);
    res.fold((f) => emit(ProductOperationFailure((f as dynamic).message ?? f.toString())), (_) => emit(ProductOperationSuccess()));
  }

  Future<void> _onDelete(DeleteProductEvent event, Emitter<ProductState> emit) async {
    emit(ProductLoading());
    final res = await deleteProduct(event.id);
    res.fold((f) => emit(ProductOperationFailure((f as dynamic).message ?? f.toString())), (_) => emit(ProductOperationSuccess()));
  }
}
