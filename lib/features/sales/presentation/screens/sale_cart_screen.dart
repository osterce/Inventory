import 'package:flutter/material.dart';
import '../../../../core/domain/entities/sale.dart';
import '../../../../di.dart';
import '../../../warehouse_management/domain/use_cases/get_warehouses.dart';
import '../../../sales/domain/use_cases/create_sale.dart';

class SaleCartScreen extends StatefulWidget {
  final List<SaleItem> cart;
  final String? userId;
  final String? branchId;
  const SaleCartScreen({required this.cart, this.userId, this.branchId, super.key});

  @override
  State<SaleCartScreen> createState() => _SaleCartScreenState();
}

class _SaleCartScreenState extends State<SaleCartScreen> {
  late List<SaleItem> _items;
  List<dynamic> _warehouses = [];
  String? _selectedWarehouseId;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _items = widget.cart.map((e) => SaleItem(productId: e.productId, quantity: e.quantity, price: e.price)).toList();
    _loadWarehouses();
  }

  Future<void> _loadWarehouses() async {
    try {
      final branchId = widget.branchId;
      if (branchId == null || branchId.isEmpty) return;
      final whRes = await sl.get<GetWarehouses>().call(branchId: branchId);
      whRes.fold((f) => _warehouses = [], (ws) => _warehouses = ws);
      if (_warehouses.isNotEmpty) {
        _selectedWarehouseId = _warehouses.first is Map ? (_warehouses.first['id']?.toString() ?? '') : ((_warehouses.first.id as String?) ?? '');
      }
      setState(() {});
    } catch (_) {}
  }

  void _editItem(int index) async {
    final it = _items[index];
    final qtyCtrl = TextEditingController(text: it.quantity.toString());
    final priceCtrl = TextEditingController(text: it.price.toString());
    final res = await showDialog<bool>(context: context, builder: (ctx) {
      return AlertDialog(
        title: const Text('Editar item'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Producto: ${it.productId}'),
          TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cantidad')),
          TextField(controller: priceCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Precio')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Guardar')),
        ],
      );
    });
    if (res == true) {
      final qty = int.tryParse(qtyCtrl.text.trim()) ?? it.quantity;
      final price = double.tryParse(priceCtrl.text.trim()) ?? it.price;
      setState(() {
        _items[index] = SaleItem(productId: it.productId, quantity: qty, price: price);
      });
    }
  }

  void _removeItem(int index) {
    setState(() => _items.removeAt(index));
  }

  Future<void> _confirmSale() async {
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('El carrito está vacío')));
      return;
    }
    if (widget.userId == null || widget.branchId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuario o sucursal no definidos')));
      return;
    }
    String? warehouseId = _selectedWarehouseId;
    if ((warehouseId == null || warehouseId.isEmpty) && _warehouses.isNotEmpty) {
      // Default to first
      warehouseId = _warehouses.first is Map ? (_warehouses.first['id']?.toString() ?? '') : ((_warehouses.first.id as String?) ?? '');
    }
    if (warehouseId == null || warehouseId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seleccione un almacén para la venta')));
      return;
    }

    final total = _items.fold<double>(0.0, (p, e) => p + (e.price * e.quantity));
    final sale = Sale(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: widget.userId!,
      branchId: widget.branchId!,
      warehouseId: warehouseId,
      total: total,
      status: 'confirmed',
      items: _items,
    );

    setState(() => _working = true);
    try {
      final res = await sl.get<CreateSale>().call(sale);
        res.fold((f) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${(f as dynamic).message ?? f}')));
        }, (r) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Venta creada correctamente')));
        // Navigate to Home and clear navigation stack so user returns to the main screen
        try {
          Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
        } catch (_) {
          // fallback: just pop twice if pushNamedAndRemoveUntil fails
          try {
            Navigator.of(context).pop();
            Navigator.of(context).pop();
          } catch (_) {}
        }
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _items.fold<double>(0.0, (p, e) => p + (e.price * e.quantity));
    return Scaffold(
      appBar: AppBar(title: const Text('Carrito'), actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(_items),
          child: const Text('Aceptar', style: TextStyle(color: Colors.white)),
        )
      ]),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(children: [
          if (_warehouses.isNotEmpty) ...[
            Align(alignment: Alignment.centerLeft, child: const Text('Almacén', style: TextStyle(fontWeight: FontWeight.bold))),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: _selectedWarehouseId,
              items: _warehouses.map((w) {
                final id = w is Map ? (w['id']?.toString() ?? '') : ((w.id as String?) ?? '');
                final name = w is Map ? (w['name']?.toString() ?? '') : ((w.name as String?) ?? '');
                return DropdownMenuItem(value: id, child: Text(name.isNotEmpty ? name : id));
              }).toList(),
              onChanged: (v) => setState(() => _selectedWarehouseId = v),
            ),
            const SizedBox(height: 12),
          ],
          Expanded(
            child: _items.isEmpty
                ? const Center(child: Text('El carrito está vacío'))
                : ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final it = _items[i];
                      return ListTile(
                        title: Text(it.productId),
                        subtitle: Text('Qty: ${it.quantity}  •  Precio: \$ ${it.price.toStringAsFixed(2)}'),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(icon: const Icon(Icons.edit), onPressed: () => _editItem(i)),
                          IconButton(icon: const Icon(Icons.delete), onPressed: () => _removeItem(i)),
                        ]),
                      );
                    },
                  ),
          ),
          ListTile(title: const Text('Total'), trailing: Text('\$ ${total.toStringAsFixed(2)}')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: ElevatedButton(
                onPressed: _working ? null : _confirmSale,
                child: _working ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Confirmar venta'),
              ),
            )
          ])
        ]),
      ),
    );
  }
}
