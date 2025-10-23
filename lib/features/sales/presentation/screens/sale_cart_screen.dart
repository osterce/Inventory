import 'package:flutter/material.dart';
import '../../../../core/domain/entities/sale.dart';
import '../../../../di.dart';
import '../../../product_management/domain/use_cases/get_products.dart';
import '../../../warehouse_management/domain/use_cases/get_warehouses.dart';
import '../../../inventory_management/domain/use_cases/get_inventory.dart';
import '../../../sales/domain/use_cases/create_sale.dart';

class SaleCartScreen extends StatefulWidget {
  final List<SaleItem> cart;
  final String? userId;
  final String? branchId;
  // callback to notify parent when an item is removed while keeping this screen open
  // signature: (productId, newQty, removedQty)
  final void Function(String productId, int newQty, int removedQty)? onItemRemoved;
  // optional ValueNotifier to listen to parent's cart changes
  final ValueNotifier<List<SaleItem>>? cartNotifier;
  const SaleCartScreen({required this.cart, this.userId, this.branchId, this.onItemRemoved, this.cartNotifier, super.key});

  @override
  State<SaleCartScreen> createState() => _SaleCartScreenState();
}

class _SaleCartScreenState extends State<SaleCartScreen> {
  late List<SaleItem> _items;
  List<dynamic> _warehouses = [];
  String? _selectedWarehouseId;
  bool _working = false;
  final Map<String, String> _productNameMap = {};
  final Map<String, String> _productQtyMap = {};

  @override
  void initState() {
    super.initState();
    _items = widget.cart.map((e) => SaleItem(productId: e.productId, quantity: e.quantity, price: e.price)).toList();
    // if a cartNotifier is provided by parent, listen for updates and sync our local _items
    try {
      widget.cartNotifier?.addListener(() {
        try {
          final parentList = widget.cartNotifier!.value;
          setState(() {
            _items = parentList.map((e) => SaleItem(productId: e.productId, quantity: e.quantity, price: e.price)).toList();
          });
        } catch (_) {}
      });
    } catch (_) {}
    _loadWarehouses();
    _loadProductNames();
    _loadProductQuantities();
  }

  Future<void> _loadProductQuantities() async {
    try {
      final branchId = widget.branchId;
      if (branchId == null || branchId.isEmpty) return;
      final whRes = await sl.get<GetWarehouses>().call(branchId: branchId);
      List<dynamic> whs = [];
      whRes.fold((f) => whs = [], (ws) => whs = ws);
      final whIds = whs.map((w) => w is Map ? (w['id']?.toString() ?? '') : ((w.id as String?) ?? '')).where((e) => e.isNotEmpty).toSet();
      if (whIds.isEmpty) return;
      final invRes = await sl.get<GetInventory>().call();
      invRes.fold((f) => null, (invList) {
        final Map<String, int> sums = {};
        for (final inv in invList) {
          try {
            final wid = inv is Map ? (inv['warehouse_id']?.toString() ?? '') : ((inv.warehouseId as String?) ?? '');
            if (!whIds.contains(wid)) continue;
            final pid = inv is Map ? (inv['product_id']?.toString() ?? inv['productId']?.toString() ?? '') : ((inv.productId as String?) ?? '');
            final qty = inv is Map ? (inv['quantity'] as int? ?? 0) : (inv.quantity ?? 0);
            final pidNorm = pid.trim();
            if (pidNorm.isEmpty) continue;
            sums[pidNorm] = (sums[pidNorm] ?? 0) + (qty as int);
          } catch (_) {}
        }
        for (final e in sums.entries) {
          _productQtyMap[e.key.trim()] = e.value.toString();
        }
      });
  if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _loadProductNames() async {
    try {
      final prodRes = await sl.get<GetProducts>().call();
      prodRes.fold((f) => null, (ps) {
        for (final p in ps) {
          try {
            final id = p is Map ? (p['id']?.toString() ?? '') : ((p.id as String?) ?? '');
            final name = p is Map ? (p['name']?.toString() ?? '') : ((p.name as String?) ?? '');
            if (id.isNotEmpty && name.isNotEmpty) _productNameMap[id] = name;
          } catch (_) {}
        }
      });
      if (mounted) setState(() {});
    } catch (_) {}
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
    // determine product id and available stock (if known)
    final pid = it.productId;
    final int originalQty = it.quantity;
    int? availableStock;
    try {
      // parse stock if present
      final raw = _productQtyMap[pid.trim()];
      if (raw != null) availableStock = int.tryParse(raw);
    } catch (_) {}

    final res = await showDialog<bool>(context: context, builder: (dctx) {
      int qty = int.tryParse(qtyCtrl.text) ?? it.quantity;
      final double unitPrice = it.price;
      String? dialogError;
      return StatefulBuilder(builder: (dctx, setState) {
        return AlertDialog(
          title: Text('Editar ${_productNameMap[it.productId] ?? it.productId}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            // Show available stock and remaining after selection when known (moved above controls)
            if (availableStock != null) ...[
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Disponible: ${originalQty + availableStock}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                // remaining after current qty selection
                Text('Quedan: ${ (originalQty + availableStock) - qty }', style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ]),
              const SizedBox(height: 8),
            ],
            Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                onPressed: () {
                  if (qty > 1) {
                    setState(() {
                      qty = qty - 1;
                      qtyCtrl.text = qty.toString();
                      dialogError = null;
                    });
                  }
                },
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.grey.shade300)),
                child: Text('$qty', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              IconButton(
                onPressed: () {
                  // allow increase up to originalQty + availableStock (if known)
                  if (availableStock != null) {
                    final avail = availableStock;
                    final maxAllowed = originalQty + avail;
                    if (qty >= maxAllowed) {
                      setState(() {
                        dialogError = 'Stock máximo alcanzado: $maxAllowed';
                      });
                      return;
                    }
                  }
                  setState(() {
                    qty = qty + 1;
                    qtyCtrl.text = qty.toString();
                    dialogError = null;
                  });
                },
                icon: const Icon(Icons.add_circle_outline),
              ),
            ]),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Precio unitario', style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 4),
                Text('${unitPrice.toStringAsFixed(2)} Bs.-', style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                const Text('Total', style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 4),
                Text('${(qty * unitPrice).toStringAsFixed(2)} Bs.-', style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ]),
            if (dialogError != null) Padding(padding: const EdgeInsets.only(top:8.0), child: Text(dialogError!, style: const TextStyle(color: Colors.red))),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(dctx).pop(false), child: const Text('Cancelar')),
            TextButton(onPressed: () {
              final q = int.tryParse(qtyCtrl.text.trim()) ?? qty;
              if (q < 1) {
                setState(() {
                  dialogError = 'La cantidad debe ser al menos 1';
                });
                return;
              }
              // enforce upper bound if stock known
              if (availableStock != null) {
                final avail = availableStock;
                if (q > (originalQty + avail)) {
                  setState(() {
                    dialogError = 'La cantidad no puede exceder el stock disponible (${originalQty + avail})';
                  });
                  return;
                }
              }
              qty = q;
              Navigator.of(dctx).pop(true);
            }, child: const Text('Guardar')),
          ],
        );
      });
    });
    if (res == true) {
      final qty = int.tryParse(qtyCtrl.text.trim()) ?? it.quantity;
      final price = double.tryParse(priceCtrl.text.trim()) ?? it.price;
      setState(() {
        // update item
        _items[index] = SaleItem(productId: it.productId, quantity: qty, price: price);
        // update cached stock map: decrease/increase by delta
          try {
          final key = pid.trim();
          final current = int.tryParse(_productQtyMap[key] ?? '0') ?? 0;
          final delta = qty - originalQty; // positive => took more, negative => returned stock
          int newStock = (current - delta);
          if (newStock <= 0) {
            _productQtyMap.remove(key);
          } else {
            _productQtyMap[key] = newStock.toString();
          }
        } catch (_) {}
      });
    }
  }

  void _removeItem(int index) {
    // ask for confirmation before removing
    showDialog<bool>(context: context, builder: (dctx) {
      return AlertDialog(
        title: const Text('Confirmar eliminación'),
        content: const Text('¿Desea eliminar este ítem del carrito?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dctx).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(dctx).pop(true), child: const Text('Eliminar')),
        ],
      );
    }).then((confirmed) {
      if (confirmed != true) return;
      // perform removal and update cached stock map
      final it = _items[index];
      final pid = it.productId;
      final originalQty = it.quantity;
      setState(() {
        _items.removeAt(index);
        try {
          final key = pid.trim();
          final current = int.tryParse(_productQtyMap[key] ?? '0') ?? 0;
          // removing the item returns its quantity to the available stock
          final delta = 0 - originalQty; // negative => returned stock
          int newStock = (current - delta);
          if (newStock <= 0) {
            _productQtyMap.remove(key);
          } else {
            _productQtyMap[key] = newStock.toString();
          }
        } catch (_) {}
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ítem eliminado del carrito')));
      // Notify parent about removed quantity but keep this screen open
      try {
        // compute newQty for this product in our local _items (after removal it's either 0 or the remaining amount if duplicates existed)
        final existingIdx = _items.indexWhere((it) => it.productId == pid);
        final newQty = (existingIdx != -1) ? _items[existingIdx].quantity : 0;
        widget.onItemRemoved?.call(pid, newQty, originalQty);
      } catch (_) {}
    });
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
          // warehouse selection removed from UI per UX request
          Expanded(
            child: _items.isEmpty
                ? const Center(child: Text('El carrito está vacío'))
                : ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final it = _items[i];
                      return ListTile(
                        title: Text(_productNameMap[it.productId] ?? it.productId),
                        subtitle: Row(children: [
                          Expanded(
                            flex: 2,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                              const Text('Cant.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                              const SizedBox(height: 2),
                              Text(it.quantity.toString(), overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                            ]),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 3,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                              const Text('Precio/u', style: TextStyle(fontSize: 12, color: Colors.grey)),
                              const SizedBox(height: 2),
                              Text('${it.price.toStringAsFixed(2)} Bs.-', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                            ]),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 3,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                              const Text('Total', style: TextStyle(fontSize: 12, color: Colors.grey)),
                              const SizedBox(height: 2),
                              Text('${(it.quantity * it.price).toStringAsFixed(2)} Bs.-', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                            ]),
                          ),
                        ]),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(icon: const Icon(Icons.edit), onPressed: () => _editItem(i)),
                          IconButton(icon: const Icon(Icons.delete), onPressed: () => _removeItem(i)),
                        ]),
                      );
                    },
                  ),
          ),
          ListTile(title: const Text('Total'), trailing: Text('${total.toStringAsFixed(2)} Bs.-')),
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
