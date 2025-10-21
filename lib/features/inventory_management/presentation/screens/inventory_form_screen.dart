import 'package:flutter/material.dart';
import 'package:inventory/di.dart';
import '../../domain/use_cases/create_inventory.dart';
import '../../domain/use_cases/update_inventory.dart';
import '../../domain/use_cases/get_inventory.dart';
import '../../presentation/bloc/inventory_bloc.dart';
import '../../../product_management/domain/use_cases/get_products.dart';
import '../../../../core/data/local/app_database.dart' show InventoryData, Product;
import 'package:inventory/features/warehouse_management/domain/use_cases/get_warehouses.dart';
import 'package:inventory/features/warehouse_management/domain/entities/warehouse.dart' as wh_entity;

class InventoryFormScreen extends StatefulWidget {
  final dynamic item;
  const InventoryFormScreen({super.key, this.item});

  @override
  State<InventoryFormScreen> createState() => _InventoryFormScreenState();
}

class _InventoryFormScreenState extends State<InventoryFormScreen> {
  final _quantity = TextEditingController();
  String? _selectedProductId;
  String? _selectedWarehouseId;
  List<Product> _products = [];
  List<wh_entity.Warehouse> _warehouses = [];
  bool _loadingOptions = false;
  bool _saving = false;

  late final CreateInventory _createInventory;
  late final UpdateInventory _updateInventory;

  @override
  void initState() {
    super.initState();
    _createInventory = sl.get<CreateInventory>();
    _updateInventory = sl.get<UpdateInventory>();
    _loadOptions();
    if (widget.item != null) {
      final it = widget.item;
      if (it is InventoryData) {
        _selectedProductId = it.productId;
        _quantity.text = it.quantity.toString();
        _selectedWarehouseId = it.warehouseId;
      } else if (it is Map) {
        _selectedProductId = (it['product_id'] ?? it['productId'] ?? '').toString();
        _quantity.text = (it['quantity'] ?? '').toString();
        _selectedWarehouseId = (it['warehouse_id'] ?? it['warehouseId'] ?? '').toString();
      }
    }
  }

  Future<void> _loadOptions() async {
    setState(() => _loadingOptions = true);
    try {
      final prodRes = await sl.get<GetProducts>().call();
      prodRes.fold((f) {}, (list) {
        // products repo may return List<Product> (drift) or List<Map>
        try {
          final parsed = <Product>[];
          for (final e in list) {
            if (e is Product) {
              if (e.isActive) parsed.add(e);
            } else if (e is Map) {
              final id = e['id']?.toString() ?? '';
              final name = e['name']?.toString() ?? '';
              final description = e['description'] as String?;
              final price = (e['price'] is num) ? (e['price'] as num).toDouble() : 0.0;
              final sku = e['sku']?.toString();
              final isActiveRaw = e['is_active'] ?? e['isActive'] ?? 0;
              final bool isActive = isActiveRaw is bool
                  ? isActiveRaw
                  : (isActiveRaw is int
                      ? isActiveRaw == 1
                      : (isActiveRaw is String
                          ? (isActiveRaw == '1' || isActiveRaw.toLowerCase() == 'true')
                          : false));
              if (!isActive) continue;
              parsed.add(Product(
                id: id,
                name: name,
                description: description,
                price: price,
                sku: sku,
                isActive: isActive,
                createdAt: null,
                updatedAt: null,
              ));
            }
          }
          // Deduplicate by id (preserve first occurrence) and ensure ids are strings
          final seen = <String>{};
          final unique = <Product>[];
          for (final p in parsed) {
            final pid = p.id.toString();
            if (pid.isEmpty) continue;
            if (seen.contains(pid)) continue;
            seen.add(pid);
            unique.add(p);
          }
          _products = unique;
          // Ensure selected id exists in the items. If not, pick first or null.
          if (_selectedProductId != null && _selectedProductId!.isNotEmpty) {
            if (!seen.contains(_selectedProductId)) {
              _selectedProductId = _products.isNotEmpty ? _products.first.id : null;
            }
          } else {
            if (_products.isNotEmpty) _selectedProductId = _products.first.id;
          }
        } catch (_) {}
      });
    } catch (_) {}
    try {
      final whRes = await sl.get<GetWarehouses>().call();
      whRes.fold((f) {}, (list) {
        _warehouses = List<wh_entity.Warehouse>.from(list.map((e) => e));
        if ((_selectedWarehouseId == null || _selectedWarehouseId!.isEmpty) && _warehouses.isNotEmpty) {
          _selectedWarehouseId = _warehouses.first.id;
        }
      });
    } catch (_) {}
    if (mounted) setState(() => _loadingOptions = false);
  }

  Future<void> _save() async {
    final prod = _selectedProductId?.trim() ?? '';
    final qty = int.tryParse(_quantity.text.trim()) ?? 0;
    final wh = _selectedWarehouseId?.trim() ?? '';
    if (prod.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seleccione un producto')));
      return;
    }
    if (wh.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seleccione un almacén')));
      return;
    }
    setState(() => _saving = true);
    if (widget.item == null) {
      // Check duplicates: same productId + warehouseId
      try {
        final invRes = await sl.get<GetInventory>().call();
        bool exists = false;
        invRes.fold((f) {}, (list) {
          for (final it in list) {
            try {
              final pid = (it is Map) ? (it['product_id'] ?? it['productId'] ?? '') : (it?.productId ?? '');
              final wid = (it is Map) ? (it['warehouse_id'] ?? it['warehouseId'] ?? '') : (it?.warehouseId ?? '');
              if (pid.toString() == prod && wid.toString() == wh) { exists = true; break; }
            } catch (_) {}
          }
        });
        if (exists) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ya existe un registro de inventario para ese producto y almacén')));
          if (mounted) setState(() => _saving = false);
          return;
        }
      } catch (_) {}
      final id = DateTime.now().millisecondsSinceEpoch.toString();
      final item = InventoryData(
        id: id,
        productId: prod,
        warehouseId: wh,
        quantity: qty,
        updatedAt: DateTime.now(),
      );
      final resultCreate = await _createInventory(item);
      resultCreate.fold(
        (f) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: \\${f.toString()}'))),
        (_) {
          try {
            sl.get<InventoryBloc>().add(LoadInventory());
          } catch (_) {}
          Navigator.of(context).pop(true);
        },
      );
    } else {
  dynamic old = widget.item;
  String id;
      if (old is InventoryData) {
        id = old.id;
      } else if (old is Map) {
        id = old['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString();
      } else {
        id = DateTime.now().millisecondsSinceEpoch.toString();
      }
  final item = InventoryData(id: id, productId: prod, warehouseId: wh, quantity: qty, updatedAt: DateTime.now());
      final resultUpdate = await _updateInventory(item);
      resultUpdate.fold(
        (f) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: \\${f.toString()}'))),
        (_) {
          try {
            sl.get<InventoryBloc>().add(LoadInventory());
          } catch (_) {}
          Navigator.of(context).pop(true);
        },
      );
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.item == null ? 'Nuevo inventario' : 'Editar inventario')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: _loadingOptions
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                children: [
                  DropdownButtonFormField<String>(
                    value: _selectedProductId,
                    decoration: const InputDecoration(labelText: 'Producto'),
                    items: _products.map((p) => DropdownMenuItem<String>(value: p.id, child: Text(p.name))).toList(),
                    onChanged: (v) => setState(() => _selectedProductId = v),
                    validator: (v) => v == null || v.isEmpty ? 'Seleccione un producto' : null,
                  ),
                  TextField(controller: _quantity, decoration: const InputDecoration(labelText: 'Cantidad'), keyboardType: TextInputType.number),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _selectedWarehouseId,
                    decoration: const InputDecoration(labelText: 'Almacén'),
                    items: _warehouses.map((w) => DropdownMenuItem<String>(value: w.id, child: Text(w.name))).toList(),
                    onChanged: (v) => setState(() => _selectedWarehouseId = v),
                    validator: (v) => v == null || v.isEmpty ? 'Seleccione un almacén' : null,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(onPressed: _saving ? null : _save, child: _saving ? const CircularProgressIndicator() : const Text('Guardar')),
                ],
              ),
      ),
    );
  }
}
