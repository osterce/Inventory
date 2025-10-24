import 'package:flutter/material.dart';
import 'package:inventory/di.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/use_cases/create_inventory.dart';
import '../../domain/use_cases/update_inventory.dart';
import '../../domain/use_cases/get_inventory.dart';
import '../../presentation/bloc/inventory_bloc.dart';
import '../../../product_management/domain/use_cases/get_products.dart';
import '../../../../core/data/local/app_database.dart' show InventoryData, Product, AppDatabase;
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

  Future<void> _showTransferDialog() async {
    // Only allow when editing an existing inventory item
    if (widget.item == null) return;

    // Resolve current item values
    dynamic old = widget.item;
    String currentWarehouse = '';
    int currentQty = 0;
    String productId = '';
    String currentId = '';
    if (old is InventoryData) {
      currentWarehouse = old.warehouseId;
      currentQty = old.quantity;
      productId = old.productId;
      currentId = old.id;
    } else if (old is Map) {
      currentWarehouse = (old['warehouse_id'] ?? old['warehouseId'] ?? '').toString();
      currentQty = int.tryParse((old['quantity'] ?? '').toString()) ?? 0;
      productId = (old['product_id'] ?? old['productId'] ?? '').toString();
      currentId = (old['id'] ?? '').toString();
    }
    if (currentWarehouse.isEmpty) return;

    // Prepare list of destination warehouses excluding current
    final destOptions = _warehouses.where((w) => w.id != currentWarehouse).toList();
    if (destOptions.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay otros almacenes disponibles para transferir')));
      return;
    }

  String destWarehouseId = destOptions.first.id;
    final qtyController = TextEditingController(text: currentQty > 0 ? '1' : '0');

    

    final confirmed = await showDialog<bool>(context: context, builder: (ctx) {
      return AlertDialog(
        title: const Text('Transferir inventario'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: destWarehouseId,
            items: destOptions.map((w) => DropdownMenuItem(value: w.id, child: Text(w.name))).toList(),
            onChanged: (v) {
              if (v != null) destWarehouseId = v;
            },
            decoration: const InputDecoration(labelText: 'Almacén destino'),
          ),
          const SizedBox(height: 8),
          TextField(controller: qtyController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Cantidad a transferir (max $currentQty)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Transferir')),
        ],
      );
    });

  if (confirmed != true) return;

    final transferQty = int.tryParse(qtyController.text.trim()) ?? 0;
    if (transferQty <= 0 || transferQty > currentQty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cantidad inválida para transferir')));
      return;
    }
    if (destWarehouseId.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seleccione un almacén destino')));
      return;
    }

    setState(() => _saving = true);
    try {
      // Try to find an existing inventory record in the destination for same product
      final invRes = await sl.get<GetInventory>().call();
      InventoryData? destExisting;
      String? destExistingId;
      invRes.fold((f) {}, (list) {
        for (final it in list) {
          try {
            if (it is InventoryData) {
              if (it.productId == productId && it.warehouseId == destWarehouseId) {
                destExisting = it;
                destExistingId = it.id;
                break;
              }
            } else if (it is Map) {
              final pid = (it['product_id'] ?? it['productId'] ?? '').toString();
              final wid = (it['warehouse_id'] ?? it['warehouseId'] ?? '').toString();
              if (pid == productId && wid == destWarehouseId) {
                destExistingId = (it['id'] ?? '').toString();
                // We don't have a typed InventoryData, but we can read quantity
                final q = int.tryParse((it['quantity'] ?? '').toString()) ?? 0;
                destExisting = InventoryData(id: destExistingId ?? DateTime.now().millisecondsSinceEpoch.toString(), productId: pid, warehouseId: wid, quantity: q, updatedAt: DateTime.now());
                break;
              }
            }
          } catch (_) {}
        }
      });
      if (destExisting != null) {
        final de = destExisting!;
        // Update existing destination record: increase quantity
        final updatedDest = InventoryData(
          id: de.id,
          productId: de.productId,
          warehouseId: de.warehouseId,
          quantity: de.quantity + transferQty,
          updatedAt: DateTime.now(),
        );
        
        final updDestRes = await _updateInventory(updatedDest);
        updDestRes.fold((f) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error actualizando inventario destino: ${f.toString()}')));
          return;
        }, (_) async {
          // After destination updated, update source
          final remaining = currentQty - transferQty;
          
          final updatedItem = InventoryData(id: currentId.isNotEmpty ? currentId : DateTime.now().millisecondsSinceEpoch.toString(), productId: productId, warehouseId: currentWarehouse, quantity: remaining, updatedAt: DateTime.now());
          final updRes = await _updateInventory(updatedItem);
          updRes.fold((f) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error actualizando inventario origen: ${f.toString()}')));
          }, (_) async {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Transferencia completada')));
            try {
              sl.get<InventoryBloc>().add(LoadInventory());
            } catch (_) {}
            // Insert transfer record into DB
            try {
              final db = sl.get<AppDatabase>();
              final supa = sl.get<SupabaseClient>();
              final currentUserId = supa.auth.currentUser?.id;
              final transferRecordId = DateTime.now().millisecondsSinceEpoch.toString();
              await db.insertTransferRaw({
                'id': transferRecordId,
                'product_id': productId,
                'from_warehouse_id': currentWarehouse,
                'to_warehouse_id': destWarehouseId,
                'quantity': transferQty,
                'user_id': currentUserId,
                'created_at': DateTime.now().toIso8601String(),
              });
              // Try to push the transfer to Supabase immediately
              try {
                final supa = sl.get<SupabaseClient>();
                final currentUserId = supa.auth.currentUser?.id;
                // Don't send the local numeric id when the remote table expects uuid.
                // Let Supabase generate the UUID primary key server-side.
                final payload = {
                  'product_id': productId,
                  'from_warehouse_id': currentWarehouse,
                  'to_warehouse_id': destWarehouseId,
                  'quantity': transferQty,
                  'user_id': currentUserId,
                  'created_at': DateTime.now().toUtc().toIso8601String(),
                };
                try {
                  final res = await supa.from('transfers').insert(payload).select();
                  // If server returned the created row, persist to local transfers.remote_id
                  try {
                    if (res.isNotEmpty) {
                      final created = res[0];
                      final remoteId = created['id']?.toString();
                      if (remoteId != null && remoteId.isNotEmpty) {
                        try {
                          // update local transfers row to store remote_id for reconciliation
                          await db.customStatement('UPDATE transfers SET remote_id = ?, user_id = ? WHERE id = ?', [remoteId, currentUserId, transferRecordId]);
                        } catch (_) {}
                      }
                    }
                  } catch (_) {}
                } catch (_) {}
              } catch (_) {}
              if (!mounted) return;
            } catch (_) {}
            if (mounted) Navigator.of(context).pop(true);
          });
        });
      } else {
        // No existing destination record: create one
        final newId = DateTime.now().millisecondsSinceEpoch.toString();
        
        final newItem = InventoryData(id: newId, productId: productId, warehouseId: destWarehouseId, quantity: transferQty, updatedAt: DateTime.now());
        final createRes = await _createInventory(newItem);
        createRes.fold((f) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error creando inventario destino: ${f.toString()}')));
          debugPrint('Transfer: error creating destination inventory: ${f.toString()}');
        }, (_) async {
          
          // Reduce quantity in source and update
          final remaining = currentQty - transferQty;
          
          final updatedItem = InventoryData(id: currentId.isNotEmpty ? currentId : DateTime.now().millisecondsSinceEpoch.toString(), productId: productId, warehouseId: currentWarehouse, quantity: remaining, updatedAt: DateTime.now());
          final updRes = await _updateInventory(updatedItem);
          updRes.fold((f) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error actualizando inventario origen: ${f.toString()}')));
          }, (_) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Transferencia completada')));
            try {
              sl.get<InventoryBloc>().add(LoadInventory());
            } catch (_) {}
            Navigator.of(context).pop(true);
          });
        });
      }
    } catch (e) {
      debugPrint('Transfer: unexpected error: ${e.toString()}');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error transfiriendo: ${e.toString()}')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
                  Row(children: [
                    Expanded(child: ElevatedButton(onPressed: _saving ? null : _save, child: _saving ? const CircularProgressIndicator() : const Text('Guardar'))),
                    if (widget.item != null) const SizedBox(width: 8),
                    if (widget.item != null)
                      OutlinedButton(onPressed: _saving ? null : _showTransferDialog, child: const Text('Transferir'))
                  ]),
                ],
              ),
      ),
    );
  }
}
