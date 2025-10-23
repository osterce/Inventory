import 'package:flutter/material.dart';
// sales bloc not required in this stripped view
import '../../../../core/domain/entities/sale.dart';
import '../../../../di.dart';
import '../../domain/use_cases/initialize_new_sale.dart';
import '../../../product_management/domain/use_cases/get_products.dart';
import '../../../warehouse_management/domain/use_cases/get_warehouses.dart';
import '../../../inventory_management/domain/use_cases/get_inventory.dart';
import '../../../../core/data/local/app_database.dart';
import 'sale_cart_screen.dart';
import 'dart:developer' as developer;
// Blocs and events not needed in the stripped informational view

class SaleFormScreen extends StatefulWidget {
  final Sale? sale;
  const SaleFormScreen({this.sale, super.key});

  @override
  State<SaleFormScreen> createState() => _SaleFormScreenState();
}

class _SaleFormScreenState extends State<SaleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  String? _userId;
  String? _branchId;
  final List<SaleItem> _items = [];
  // no inventory/product selection needed in this stripped view
  final TextEditingController _userController = TextEditingController();
  String? _userName;
  String? _branchName;
  List<dynamic> _products = [];
  final List<SaleItem> _cart = [];
  // notifier so child screens can listen to cart changes
  final ValueNotifier<List<SaleItem>> _cartNotifier = ValueNotifier<List<SaleItem>>([]);
  bool _badgeShrink = false;
  final Map<String, String> _productQtyMap = {};
  bool _quantitiesLoaded = false;

  String? _productIdFor(dynamic p) {
    try {
      if (p is Map) {
        return (p['id']?.toString() ?? p['product_id']?.toString() ?? p['productId']?.toString() ?? p['uuid']?.toString() ?? p['code']?.toString());
      }
      try {
        final v = p.id;
        if (v != null) return v.toString();
      } catch (_) {}
      try {
        final v = p.productId;
        if (v != null) return v.toString();
      } catch (_) {}
      try {
        final v = p.uuid;
        if (v != null) return v.toString();
      } catch (_) {}
      try {
        final m = p.toJson();
        if (m is Map) return (m['id']?.toString() ?? m['product_id']?.toString());
      } catch (_) {}
    } catch (_) {}
    return null;
  }

  String _qtyFor(dynamic p) {
    try {
      // If we have a cached inventory value for this product id, return it
      String? pid;
      try {
        pid = _productIdFor(p);
      } catch (_) {}
      if (pid != null && pid.isNotEmpty && _productQtyMap.containsKey(pid)) {
        return _productQtyMap[pid]!;
      }
    } catch (_) {}
    try {
      if (p is Map) {
        return (p['quantity']?.toString() ?? p['stock']?.toString() ?? p['available']?.toString() ?? '-');
      }
      // For typed objects attempt getters inside try/catch to avoid NoSuchMethodError
      try {
        final v = p.quantity;
        if (v != null) return v.toString();
      } catch (_) {}
      try {
        final v = p.stock;
        if (v != null) return v.toString();
      } catch (_) {}
      try {
        final v = p.available;
        if (v != null) return v.toString();
      } catch (_) {}
      // Try to call toJson or toMap if available and extract common keys
      try {
        final m = p.toJson();
        if (m is Map) return (m['quantity']?.toString() ?? m['stock']?.toString() ?? m['available']?.toString() ?? '-');
      } catch (_) {}
      try {
        final m = p.toMap();
        if (m is Map) return (m['quantity']?.toString() ?? m['stock']?.toString() ?? m['available']?.toString() ?? '-');
      } catch (_) {}
    } catch (_) {}
    // If we've loaded quantities and didn't find any value for this product,
    // return '0' (no stock) instead of '-' to indicate known zero availability.
    try {
      if (_quantitiesLoaded) return '0';
    } catch (_) {}
    return '-';
  }

  Future<void> _loadProductQuantities() async {
    try {
      if (_branchId == null || _branchId!.isEmpty) return;
      // get warehouses for branch
      final whRes = await sl.get<GetWarehouses>().call(branchId: _branchId);
      List<dynamic> whs = [];
      whRes.fold((f) => whs = [], (ws) => whs = ws);
      final whIds = whs.map((w) => w is Map ? (w['id']?.toString() ?? '') : ((w.id as String?) ?? '')).where((e) => e.isNotEmpty).toSet();
      // Log warehouses for this branch (ids + optional names) for debugging
      try {
        final List<Map<String, String>> whDebug = [];
        for (final w in whs) {
          try {
            if (w is Map) {
              whDebug.add({'id': w['id']?.toString() ?? '', 'name': w['name']?.toString() ?? ''});
            } else {
              final wid = (w.id as String?) ?? '';
              final wname = (w.name as String?) ?? '';
              whDebug.add({'id': wid, 'name': wname});
            }
          } catch (_) {
            whDebug.add({'id': '', 'name': ''});
          }
        }
        developer.log('warehouses_for_branch: ${whDebug.toString()}', name: 'sale_form');
      } catch (_) {}
      if (whIds.isEmpty) return;
      // get inventory and sum quantities per product for these warehouses
      final invRes = await sl.get<GetInventory>().call();
      invRes.fold((f) => null, (invList) {
        try { developer.log('inventory_raw_count: ${invList.length}', name: 'sale_form'); } catch (_) {}
        final Map<String, int> sums = {};
        int considered = 0;
        int used = 0;
        for (final inv in invList) {
          considered++;
          final wid = inv is Map ? (inv['warehouse_id']?.toString() ?? '') : ((inv.warehouseId as String?) ?? '');
          if (!whIds.contains(wid)) continue;
          used++;
          final pid = inv is Map ? (inv['product_id']?.toString() ?? inv['productId']?.toString() ?? '') : ((inv.productId as String?) ?? '');
          final qty = inv is Map ? (inv['quantity'] as int? ?? 0) : (inv.quantity ?? 0);
          // normalize pid
          final pidNorm = pid.trim();
          // log each inventory row we're using
          try {
            developer.log('inventory_row - wid=$wid pid="$pid" pidNorm="$pidNorm" qty=$qty', name: 'sale_form');
          } catch (_) {}
          if (pidNorm.isEmpty) continue;
          sums[pidNorm] = (sums[pidNorm] ?? 0) + (qty as int);
        }
        try { developer.log('inventory_considered: $considered used_rows: $used', name: 'sale_form'); } catch (_) {}
        // fill string map
        for (final entry in sums.entries) {
          final k = entry.key.trim();
          _productQtyMap[k] = entry.value.toString();
        }
        try {
          developer.log('inventory_sums: ${sums.toString()}', name: 'sale_form');
          developer.log('productQtyMap: ${_productQtyMap.toString()}', name: 'sale_form');
        } catch (_) {}
      });
      try {
        _quantitiesLoaded = true;
        developer.log('product quantities loaded', name: 'sale_form');
      } catch (_) {}
      if (mounted) setState(() {});
    } catch (_) {}
  }

  void _filterProductsByBranch() {
    try {
      if (_productQtyMap.isEmpty) return;
      final filtered = _products.where((p) {
  final pid = _productIdFor(p) ?? (p is Map ? (p['id']?.toString() ?? '') : ((p.id as String?) ?? ''));
  if (pid.isEmpty) return false;
        final v = _productQtyMap[pid.trim()];
        if (v == null) return false;
        final n = int.tryParse(v) ?? 0;
        return n > 0;
      }).toList();
      _products = filtered;
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    if (widget.sale != null) {
      _userId = widget.sale!.userId;
      _branchId = widget.sale!.branchId;
  // warehouse info not used in stripped view
      _items.addAll(widget.sale!.items);
      // Fetch user display name from local DB
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final db = sl.get<AppDatabase>();
          if (_userId != null && _userId!.isNotEmpty) {
            final u = await db.getUserById(_userId!);
            final String name = u?.name ?? u?.email ?? _userId!;
            // fetch branch name if branchId present
            String? branchN;
            if (_branchId != null && _branchId!.isNotEmpty) {
              try {
                final branches = await db.getAllBranches();
                final b = branches.firstWhere((br) => br.id == _branchId, orElse: () => Branche(id: '', name: '', isActive: true));
                branchN = (b.name.isNotEmpty) ? b.name : null;
              } catch (_) {}
            }
            setState(() {
              _userName = name;
              _branchName = branchN;
              _userController.text = name;
            });
          }
        } catch (_) {}
      });
    }
    else {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final initRes = await sl.get<InitializeNewSale>().call();
          await initRes.fold((f) async {
            // ignore failures here; user can manually pick values
          }, (r) async {
            setState(() {
              _userId = r.userId;
              _branchId = r.branchId;
            });
            // load product quantities for the branch
            await _loadProductQuantities();
            // ensure products are filtered after quantities are available
            _filterProductsByBranch();
            if (mounted) setState(() {});
                // fetch user display name from local DB
                try {
                  final db = sl.get<AppDatabase>();
                  final u = await db.getUserById(r.userId);
                  final String name = u?.name ?? u?.email ?? r.userId;
                  // fetch branch name
                  String? branchN;
                  try {
                    final branches = await db.getAllBranches();
                    final b = branches.firstWhere((br) => br.id == r.branchId, orElse: () => Branche(id: '', name: '', isActive: true));
                    branchN = (b.name.isNotEmpty) ? b.name : null;
                  } catch (_) {}
                  setState(() { _userName = name; _userController.text = name; _branchName = branchN; });
                } catch (_) {}
                return;
          });
        } catch (_) {}
      });
    }
    // Load products
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final prodRes = await sl.get<GetProducts>().call();
        prodRes.fold((f) => _products = [], (ps) => _products = ps);
        await _loadProductQuantities();
        // filter products to only those available in the branch
        _filterProductsByBranch();
        setState(() {});
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _userController.dispose();
    super.dispose();
  }

  // Form is informational-only in this stripped-down view.

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sale == null ? 'Nueva venta' : 'Editar venta'),
        actions: [
            Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: GestureDetector(
                onTap: () async {
                // ensure notifier reflects current cart before opening
                _cartNotifier.value = List<SaleItem>.from(_cart);
                final updated = await Navigator.of(context).push<List<SaleItem>>(MaterialPageRoute(builder: (ctx) => SaleCartScreen(
                      cart: _cart,
                      userId: _userId,
                      branchId: _branchId,
                      onItemRemoved: (productId, newQty, removedQty) {
                        try {
                          // update local cart quantities: subtract removedQty or remove item
                          final prevCount = _cart.length;
                          final idx = _cart.indexWhere((it) => it.productId == productId);
                          if (idx != -1) {
                            if (newQty > 0) {
                              final existing = _cart[idx];
                              _cart[idx] = SaleItem(productId: existing.productId, quantity: newQty, price: existing.price);
                            } else {
                              _cart.removeAt(idx);
                            }
                            if (mounted) setState(() {});
                            // update notifier and animate when decreased
                            _cartNotifier.value = List<SaleItem>.from(_cart);
                            final newCount = _cart.length;
                            if (newCount < prevCount) {
                              try {
                                setState(() => _badgeShrink = true);
                                Future.delayed(const Duration(milliseconds: 250), () { if (mounted) setState(() => _badgeShrink = false); });
                              } catch (_) {}
                            }
                          }
                        } catch (_) {}
                      },
                      cartNotifier: _cartNotifier,
                    )));
                if (updated != null) {
                  setState(() {
                    _cart
                      ..clear()
                      ..addAll(updated);
                  });
                  // After a sale is created the cart returns an empty list;
                  // refresh product quantities and filtering so the form
                  // reflects updated stock immediately.
                  try {
                    await _loadProductQuantities();
                    _filterProductsByBranch();
                    if (mounted) setState(() {});
                  } catch (_) {}
                }
              },
              child: SizedBox(
                width: 48,
                child: Stack(children: [
                  const Align(alignment: Alignment.center, child: Icon(Icons.shopping_cart)),
                  if (_cart.isNotEmpty)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        transitionBuilder: (child, animation) {
                          final offsetAnim = Tween<Offset>(begin: const Offset(0, -0.2), end: Offset.zero).animate(animation);
                          return SlideTransition(
                            position: offsetAnim,
                            child: ScaleTransition(scale: animation, child: child),
                          );
                        },
                        child: AnimatedScale(
                          key: ValueKey<int>(_cart.length),
                          scale: _badgeShrink ? 0.7 : 1.0,
                          duration: const Duration(milliseconds: 200),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(12)),
                            constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                            child: Center(child: Text('${_cart.length}', style: const TextStyle(color: Colors.white, fontSize: 11))),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(children: [
            // User (seller) display
            Align(alignment: Alignment.topRight, child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(_userName ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
              if (_branchName != null) Text(_branchName!, style: const TextStyle(color: Colors.grey)),
            ])),
            const SizedBox(height: 12),
            // Products list
            Expanded(
              child: ListView.builder(
                itemCount: _products.length,
                itemBuilder: (ctx, i) {
                  final p = _products[i];
                  final id = p is Map ? (p['id']?.toString() ?? '') : ((p.id as String?) ?? '');
                  final name = p is Map ? (p['name']?.toString() ?? '') : ((p.name as String?) ?? '');
                  final desc = p is Map ? (p['description']?.toString() ?? '') : ((p.description as String?) ?? '');
          final priceStr = p is Map ? (p['price']?.toString() ?? '0') : ((p.price as double?)?.toString() ?? '0');
          final qtyStr = _qtyFor(p);

                  // Debug log for product card values to help trace why qty may be '-'
                  try {
                    final pid = _productIdFor(p) ?? id;
                    developer.log('product_card - id=$pid name=$name price=$priceStr qty=$qtyStr type=${p.runtimeType}', name: 'sale_form');
                  } catch (_) {}

                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: ListTile(
                      title: Text(name),
                      subtitle: Text(desc),
                        trailing: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    const Text('Cantidad', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                    const SizedBox(height: 2),
                                    Text(qtyStr, style: const TextStyle(fontWeight: FontWeight.w600)),
                                  ],
                                ),
                                const SizedBox(width: 50),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    const Text('Precio', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                    const SizedBox(height: 2),
                                    Text('\$ $priceStr', style: const TextStyle(fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      onTap: () async {
                        // Ask quantity and price (default price from product)
                        final qtyCtrl = TextEditingController(text: '1');
                        // Use product price as fixed price in dialog (remove editable price field)
                        final double productPrice = double.tryParse(priceStr) ?? 0.0;
                        final messenger = ScaffoldMessenger.of(context);
                        int qty = int.tryParse(qtyCtrl.text) ?? 1;
                        String? dialogError;
                        // Determine available stock for this product (if known)
                        int? availableStock;
                        try {
                          final pid = _productIdFor(p) ?? id;
                          final s = _productQtyMap[pid.trim()];
                          if (s != null) availableStock = int.tryParse(s);
                        } catch (_) {}
                        final result = await showDialog<bool>(context: context, builder: (dctx) {
                          return StatefulBuilder(builder: (dctx, setState) {
                            return AlertDialog(
                              title: Text('Agregar $name al carrito'),
                              content: Column(mainAxisSize: MainAxisSize.min, children: [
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
                                      // If availableStock is known, don't allow exceeding it
                                      if (availableStock != null) {
                                        if (qty >= availableStock) {
                                          setState(() {
                                            dialogError = 'Stock máximo alcanzado: $availableStock';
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
                                // Show unit price and live total
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    const Text('Precio unitario', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                    const SizedBox(height: 4),
                                    Text('${productPrice.toStringAsFixed(2)} Bs.-', style: const TextStyle(fontWeight: FontWeight.w600)),
                                  ]),
                                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                    const Text('Total', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                    const SizedBox(height: 4),
                                    Text('${(qty * productPrice).toStringAsFixed(2)} Bs.-', style: const TextStyle(fontWeight: FontWeight.w700)),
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
                                  if (availableStock != null && q > availableStock) {
                                    setState(() {
                                      dialogError = 'La cantidad no puede exceder el stock disponible ($availableStock)';
                                    });
                                    return;
                                  }
                                  qty = q;
                                  Navigator.of(dctx).pop(true);
                                }, child: const Text('Agregar')),
                              ],
                            );
                          });
                        });
                        if (result == true) {
                          final qty = int.tryParse(qtyCtrl.text.trim()) ?? 1;
                          final price = productPrice;
                          setState(() {
                            try {
                              // If the product is already in the cart, sum quantities instead of adding a duplicate
                              final existingIndex = _cart.indexWhere((it) => (it.productId) == id);
                              if (existingIndex != -1) {
                                final existing = _cart[existingIndex];
                                final newQty = (existing.quantity) + qty;
                                final updatedItem = SaleItem(productId: id, quantity: newQty, price: price);
                                _cart[existingIndex] = updatedItem;
                              } else {
                                _cart.add(SaleItem(productId: id, quantity: qty, price: price));
                              }
                              // Update cached product quantities if present
                              final pid = _productIdFor(p) ?? id;
                              final key = pid.trim();
                              if (_productQtyMap.containsKey(key)) {
                                final current = int.tryParse(_productQtyMap[key] ?? '0') ?? 0;
                                final updated = (current - qty).clamp(0, current);
                                _productQtyMap[key] = updated.toString();
                                // If stock dropped to zero, remove product from the available list
                                if (updated <= 0) {
                                  _products.removeWhere((pp) {
                                    final ppId = _productIdFor(pp) ?? (pp is Map ? (pp['id']?.toString() ?? '') : ((pp.id as String?) ?? ''));
                                    return ppId.trim() == key;
                                  });
                                }
                              }
                            } catch (_) {}
                          });
                          if (!mounted) return;
                          messenger.showSnackBar(SnackBar(content: Text('Agregado $name x$qty')));
                        }
                      },
                    ),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
