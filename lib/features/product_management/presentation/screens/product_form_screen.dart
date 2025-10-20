import 'dart:async';
import 'package:flutter/material.dart';
import 'package:inventory/di.dart';
import '../../domain/use_cases/create_product.dart';
import '../../domain/use_cases/update_product.dart';
import '../../presentation/bloc/product_bloc.dart';
import '../../../../core/data/local/app_database.dart' show Product;

class ProductFormScreen extends StatefulWidget {
  final dynamic product; // can be Product or Map
  const ProductFormScreen({super.key, this.product});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _sku = TextEditingController();
  bool _isActive = true;

  late final CreateProduct _createProduct;
  late final UpdateProduct _updateProduct;

  @override
  void initState() {
    super.initState();
    _createProduct = sl.get<CreateProduct>();
    _updateProduct = sl.get<UpdateProduct>();
    if (widget.product != null) {
      final p = widget.product;
      if (p is Product) {
        _name.text = p.name;
        _description.text = p.description ?? '';
        _price.text = p.price.toString();
        _sku.text = p.sku ?? '';
        _isActive = p.isActive;
      } else if (p is Map) {
        _name.text = (p['name'] ?? '').toString();
        _description.text = (p['description'] ?? '').toString();
        _price.text = (p['price'] ?? '').toString();
        _sku.text = (p['sku'] ?? '').toString();
        _isActive = p['is_active'] == null ? true : (p['is_active'] == true || p['is_active'] == 1);
      }
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('El nombre es requerido')));
      return;
    }
    final desc = _description.text.trim();
    final price = double.tryParse(_price.text.trim()) ?? 0.0;
    final sku = _sku.text.trim().isEmpty ? null : _sku.text.trim();

    if (widget.product == null) {
      // create
      final id = DateTime.now().millisecondsSinceEpoch.toString();
      final product = Product(
        id: id,
        name: name,
        description: desc.isEmpty ? null : desc,
        price: price,
        sku: sku,
        isActive: _isActive,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      final res = await _createProduct(product);
      res.fold((f) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: \\${(f as dynamic).message ?? f.toString()}')));
      }, (_) {
        try { sl.get<ProductBloc>().add(LoadProducts()); } catch (_) {}
        Navigator.of(context).pop(true);
      });
    } else {
      // update
      dynamic old = widget.product;
      String id;
      DateTime? createdAt;
      if (old is Product) {
        id = old.id;
        createdAt = old.createdAt;
      } else if (old is Map) {
        id = old['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString();
        createdAt = old['created_at'] != null ? DateTime.tryParse(old['created_at'] as String) : null;
      } else {
        id = DateTime.now().millisecondsSinceEpoch.toString();
      }
      final product = Product(
        id: id,
        name: name,
        description: desc.isEmpty ? null : desc,
        price: price,
        sku: sku,
        isActive: _isActive,
        createdAt: createdAt,
        updatedAt: DateTime.now(),
      );
      final res = await _updateProduct(product);
      res.fold((f) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: \\${(f as dynamic).message ?? f.toString()}')));
      }, (_) {
        try { sl.get<ProductBloc>().add(LoadProducts()); } catch (_) {}
        Navigator.of(context).pop(true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.product == null ? 'Nuevo producto' : 'Editar producto')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nombre')),
            TextField(controller: _description, decoration: const InputDecoration(labelText: 'Descripción')),
            TextField(controller: _price, decoration: const InputDecoration(labelText: 'Precio'), keyboardType: TextInputType.number),
            TextField(controller: _sku, decoration: const InputDecoration(labelText: 'SKU (opcional)')),
            SwitchListTile(value: _isActive, onChanged: (v) => setState(() => _isActive = v), title: const Text('Activo')),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _save, child: const Text('Guardar')),
          ],
        ),
      ),
    );
  }
}
