import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:developer' as developer;
import 'package:inventory/di.dart';
import '../../../product_management/domain/use_cases/get_products.dart';
import '../../../../core/data/local/app_database.dart' show Product;
import '../../../warehouse_management/domain/use_cases/get_warehouses.dart';
import '../../../warehouse_management/domain/entities/warehouse.dart';
import '../../presentation/bloc/inventory_bloc.dart';

class InventoryListScreen extends StatefulWidget {
  const InventoryListScreen({super.key});

  @override
  State<InventoryListScreen> createState() => _InventoryListScreenState();
}

class _InventoryListScreenState extends State<InventoryListScreen> {
  final Map<String, String> _productNames = {};
  final Map<String, String> _warehouseNames = {};

  String? _selectedProductId;
  String? _selectedWarehouseId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<InventoryBloc>().add(LoadInventory());
      _loadProducts();
      _loadWarehouses();
    });
  }

  Future<void> _loadProducts() async {
    try {
      final res = await sl.get<GetProducts>().call();
      res.fold((_) {}, (list) {
        for (final dynamic e in list) {
          try {
            if (e is Product) {
              _productNames[e.id] = e.name;
              continue;
            }
            if (e is Map) {
              final id = (e['id'] ?? e['productId'])?.toString() ?? '';
              final name = e['name']?.toString() ?? id;
              if (id.isNotEmpty) _productNames[id] = name;
            }
          } catch (_) {}
        }
      });
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _loadWarehouses() async {
    try {
      final res = await sl.get<GetWarehouses>().call();
      res.fold((_) {}, (list) {
        for (final dynamic e in list) {
          try {
            if (e is Warehouse) {
              _warehouseNames[e.id] = e.name;
              continue;
            }
            if (e is Map) {
              final id = (e['id'] ?? e['warehouseId'])?.toString() ?? '';
              final name = e['name']?.toString() ?? id;
              if (id.isNotEmpty) _warehouseNames[id] = name;
            }
          } catch (_) {}
        }
      });
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    context.read<InventoryBloc>().add(LoadInventory());
    await _loadProducts();
    await _loadWarehouses();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventarios'),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: BlocListener<InventoryBloc, InventoryState>(
        listener: (context, state) {
          // Log state transitions relevant to deletion for easier debugging
          if (state is InventoryLoading) {
            developer.log('Inventory: loading...', name: 'inventory');
          } else if (state is InventoryOperationFailure) {
            developer.log('Inventory: operation failure - ${state.message}', name: 'inventory', level: 900);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${state.message}')));
          } else if (state is InventoryLoaded) {
            developer.log('Inventory: loaded ${state.items.length} items', name: 'inventory');
          } else if (state is InventoryOperationSuccess) {
            developer.log('Inventory: operation success', name: 'inventory');
            // Refresh list and show confirmation
            context.read<InventoryBloc>().add(LoadInventory());
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Item eliminado')));
          }
        },
        child: BlocBuilder<InventoryBloc, InventoryState>(
          builder: (context, state) {
          if (state is InventoryLoading) return const Center(child: CircularProgressIndicator());
          if (state is InventoryOperationFailure) return Center(child: Text('Error: ${state.message}'));
          if (state is InventoryLoaded) {
            final items = state.items;
            if (items.isEmpty) return const Center(child: Text('No hay registros de inventario'));

            final filtered = items.where((it) {
              final pid = _extractField(it, ['product_id', 'productId', 'productId']);
              final wid = _extractField(it, ['warehouse_id', 'warehouseId', 'warehouseId']);
              if (_selectedProductId != null && _selectedProductId!.isNotEmpty && pid != _selectedProductId) return false;
              if (_selectedWarehouseId != null && _selectedWarehouseId!.isNotEmpty && wid != _selectedWarehouseId) return false;
              return true;
            }).toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Filtros', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _selectedProductId = null;
                                    _selectedWarehouseId = null;
                                  });
                                },
                                child: const Text('Limpiar'),
                              )
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Producto', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                                    const SizedBox(height: 2),
                                    DropdownButtonFormField<String>(
                                      value: _selectedProductId,
                                      isExpanded: true,
                                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                                      items: [
                                        const DropdownMenuItem<String>(value: null, child: Text('Todos')),
                                        ..._productNames.entries.map((e) => DropdownMenuItem<String>(value: e.key, child: Text(e.value)))
                                      ],
                                      onChanged: (v) => setState(() => _selectedProductId = v),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Almacén', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                                    const SizedBox(height: 2),
                                    DropdownButtonFormField<String>(
                                      value: _selectedWarehouseId,
                                      isExpanded: true,
                                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                                      items: [
                                        const DropdownMenuItem<String>(value: null, child: Text('Todos')),
                                        ..._warehouseNames.entries.map((e) => DropdownMenuItem<String>(value: e.key, child: Text(e.value)))
                                      ],
                                      onChanged: (v) => setState(() => _selectedWarehouseId = v),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final it = filtered[idx];
                      // item raw logging removed to reduce console noise
                      final id = _extractField(it, ['id', 'inventoryId', 'id']);
                      final productId = _extractField(it, ['product_id', 'productId', 'productId']);
                      final qtyRaw = _extractField(it, ['quantity', 'qty', 'quantity']);
                      final qty = int.tryParse(qtyRaw.toString()) ?? 0;
                      final productName = _productNames[productId] ?? productId;
                      final warehouseId = _extractField(it, ['warehouse_id', 'warehouseId', 'warehouseId']);
                      final warehouseName = _warehouseNames[warehouseId] ?? 'Desconocido';
                      final avatarLabel = (productName.isNotEmpty) ? productName[0].toUpperCase() : '?';

                      return Card(
                        elevation: 1,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        child: ListTile(
                          leading: CircleAvatar(child: Text(avatarLabel)),
                          title: Text(productName, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Almacén: $warehouseName', style: const TextStyle(fontSize: 15)),
                              Text('Cantidad: $qty', style: const TextStyle(fontSize: 13)),
                            ],
                          ),
                          onTap: () async {
                            final bloc = context.read<InventoryBloc>();
                            final navigator = Navigator.of(context);
                            final res = await navigator.pushNamed('/inventory/edit', arguments: it);
                            if (!mounted) return;
                            if (res == true) bloc.add(LoadInventory());
                          },
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final idStr = id.toString();
                              final bloc = context.read<InventoryBloc>();
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Confirmar'),
                                  content: const Text('¿Deseas eliminar este item?'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
                                    TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Aceptar')),
                                  ],
                                ),
                              );
                              if (confirmed == true) {
                                developer.log('Attempting to delete inventory id=$idStr', name: 'inventory', level: 800);
                                bloc.add(DeleteInventoryEvent(idStr));
                              }
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          }

          return const Center(child: Text('Sin datos'));
        },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final bloc = context.read<InventoryBloc>();
          final navigator = Navigator.of(context);
          final res = await navigator.pushNamed('/inventory/new');
          if (!mounted) return;
          if (res == true) bloc.add(LoadInventory());
        },
        icon: const Icon(Icons.add),
        label: const Text('Nuevo inventario'),
      ),
    );
  }

  String _extractField(dynamic item, List<String> keys) {
    try {
      if (item == null) return '';
      if (item is Map) {
        for (final k in keys) {
          if (item.containsKey(k) && item[k] != null) return item[k].toString();
        }
        return '';
      }
  // Try typed access via fields. Using reflection isn't available; try common getters via dynamic
      for (final k in keys) {
        try {
          final val = itemToField(item, k);
          if (val != null) return val.toString();
        } catch (_) {}
      }
      return '';
    } catch (_) {
      return '';
    }
  }

  dynamic itemToField(dynamic item, String field) {
    // Common Dart getter names used in entities
    switch (field) {
      case 'id':
      case 'inventoryId':
        return item.id;
      case 'product_id':
      case 'productId':
        return item.productId ?? item.product_id;
      case 'warehouse_id':
      case 'warehouseId':
        return item.warehouseId ?? item.warehouse_id;
      case 'quantity':
      case 'qty':
        return item.quantity ?? item.qty;
      default:
        try {
          final val = item.toJson ? item.toJson()[field] : null;
          return val;
        } catch (_) {
          return null;
        }
    }
  }
}
