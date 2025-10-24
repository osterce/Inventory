import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/sales_bloc.dart';
import '../../../../core/domain/entities/sale.dart';
import '../../../../di.dart';
import '../../../../core/data/local/app_database.dart';
import 'dart:developer' as dev;
import 'package:intl/intl.dart';
import 'sale_form_screen.dart';
import '../../../branch_management/presentation/bloc/branch_bloc.dart';
import '../../../warehouse_management/presentation/bloc/warehouse_bloc.dart';
import '../../../product_management/presentation/bloc/product_bloc.dart';

class SalesListScreen extends StatefulWidget {
  const SalesListScreen({super.key});

  @override
  State<SalesListScreen> createState() => _SalesListScreenState();
}

class _SalesListScreenState extends State<SalesListScreen> {
  @override
  void initState() {
    super.initState();
    context.read<SalesBloc>().add(LoadSales());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ventas')),
      body: BlocBuilder<SalesBloc, SalesState>(builder: (context, state) {
        if (state is SalesLoading) return const Center(child: CircularProgressIndicator());
        if (state is SalesLoaded) {
          // Top action buttons: Nueva venta and Reporte de ventas

          // Only show the two action cards on this screen, anchored at the top
          return LayoutBuilder(builder: (context, constraints) {
            final theme = Theme.of(context);
            final cs = theme.colorScheme;
            final cardWidth = constraints.maxWidth < 420 ? constraints.maxWidth * 0.9 : 360.0;
            return SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  const SizedBox(height: 8),
                  // Nueva venta card
                  Card(
                    color: cs.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 4,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        final salesBloc = context.read<SalesBloc>();
                        final branchBloc = context.read<BranchBloc>();
                        final warehouseBloc = context.read<WarehouseBloc>();
                        final productBloc = context.read<ProductBloc>();
                        await Navigator.of(context).push(MaterialPageRoute(builder: (ctx) => MultiBlocProvider(providers: [BlocProvider<SalesBloc>.value(value: salesBloc), BlocProvider<BranchBloc>.value(value: branchBloc), BlocProvider<WarehouseBloc>.value(value: warehouseBloc), BlocProvider<ProductBloc>.value(value: productBloc)], child: const SaleFormScreen())));
                        try { salesBloc.add(LoadSales()); } catch (_) {}
                      },
                      child: SizedBox(
                        width: cardWidth,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.add_shopping_cart, size: 44, color: cs.onPrimary),
                            const SizedBox(height: 12),
                            Text('Nueva venta', style: theme.textTheme.titleMedium?.copyWith(color: cs.onPrimary, fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Detalle de ventas card
                  Card(
                    color: cs.secondary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 4,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).pushNamed('/sales/report'),
                      child: SizedBox(
                        width: cardWidth,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.receipt_long, size: 44, color: cs.onSecondary),
                            const SizedBox(height: 12),
                            Text('Ventas Realizadas', style: theme.textTheme.titleMedium?.copyWith(color: cs.onSecondary, fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ]),
              ),
            );
          });
        }
        if (state is SalesOperationFailure) return Center(child: Text('Error: ${state.message}'));
        return const SizedBox.shrink();
      }),
    );
  }
}

class SaleDetailScreen extends StatelessWidget {
  final String saleId;
  const SaleDetailScreen(this.saleId, {super.key});

  Future<Map<String, String>> _resolveNames(Sale sale) async {
    dev.log('Resolving names for sale=${sale.id}', name: 'SaleDetail');
    final db = sl.get<AppDatabase>();
    String? userName = sale.userId;
    String? branchName = sale.branchId;
    String? warehouseName = sale.warehouseId;
    try {
      final u = await db.getUserById(sale.userId);
      dev.log('User lookup result for ${sale.userId}: ${u != null ? '${u.name}/${u.email}' : 'null'}', name: 'SaleDetail');
      if (u != null) {
        if (u.name != null && u.name!.isNotEmpty) {
          userName = u.name;
        } else {
          userName = u.email;
        }
      }
    } catch (_) {}
    try {
      final branches = await db.getAllBranches();
      for (final br in branches) {
        if (br.id == sale.branchId) {
          branchName = br.name;
          dev.log('Branch resolved: id=${br.id} name=${br.name}', name: 'SaleDetail');
          break;
        }
      }
    } catch (_) {}
    try {
      final w = await db.getWarehouseByIdRaw(sale.warehouseId);
      dev.log('Warehouse raw lookup for ${sale.warehouseId}: ${w?.toString()}', name: 'SaleDetail');
      if (w != null) {
        warehouseName = (w['name']?.toString() ?? sale.warehouseId);
      }
    } catch (_) {}
    return {'user': userName ?? sale.userId, 'branch': branchName ?? sale.branchId, 'warehouse': warehouseName ?? sale.warehouseId};
  }

  // Resolve product names for items in a sale. Returns map productId -> productName.
  Future<Map<String, String>> _resolveProductNames(Sale sale) async {
    final db = sl.get<AppDatabase>();
    final Map<String, String> result = {};
    try {
  final ids = sale.items.map((it) => it.productId).where((id) => id.isNotEmpty).toSet();
      if (ids.isEmpty) return result;
      // Build a safe quoted list for SQL IN clause
      final quoted = ids.map((id) => "'${id.replaceAll("'", "''")}'").join(',');
      final rows = await db.customSelect('SELECT id, name FROM products WHERE id IN ($quoted)').get();
      for (final r in rows) {
        final id = r.data['id']?.toString() ?? '';
        final name = r.data['name']?.toString() ?? id;
        if (id.isNotEmpty) result[id] = name;
      }
      // fill missing ids with fallback to id
      for (final id in ids) {
        result.putIfAbsent(id, () => id);
      }
    } catch (e) {
      dev.log('resolveProductNames failed: $e', name: 'SaleDetail');
      // fallback: map ids to themselves
      for (final it in sale.items) {
        result.putIfAbsent(it.productId, () => it.productId);
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    // For simplicity, fetch sale from the bloc's loaded list if present
    final state = context.read<SalesBloc>().state;
    dev.log('SalesBloc state in detail: ${state.runtimeType}', name: 'SaleDetail');
    Sale? sale;
    if (state is SalesLoaded) {
      try {
        sale = state.items.firstWhere((s) => s.id == saleId);
      } catch (_) {
        sale = null;
      }
    }
  if (sale == null) return Scaffold(appBar: AppBar(title: const Text('Detalle de venta')), body: const Center(child: Text('Venta no encontrada')));

  // At this point `sale` is non-null; capture a non-nullable local variable so the
  // analyzer knows it's safe to use inside closures.
    final s = sale;
    dev.log('Sale found in detail: ${s.toMap()}', name: 'SaleDetail');
    dev.log('Sale items count: ${s.items.length}', name: 'SaleDetail');
    if (s.items.isEmpty) {
      dev.log('WARNING: sale ${s.id} has zero items', name: 'SaleDetail');
    }
    for (final it in s.items) {
      dev.log('SaleItem: product=${it.productId} qty=${it.quantity} price=${it.price}', name: 'SaleDetail');
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de venta')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: FutureBuilder<List<Map<String, String>>>(
          future: Future.wait([_resolveNames(s), _resolveProductNames(s)]),
          builder: (context, snap) {
            dev.log('Combined lookup snapshot: state=${snap.connectionState} data=${snap.data}', name: 'SaleDetail');
            final names = (snap.hasData && snap.data!.isNotEmpty) ? snap.data![0] : {'user': s.userId, 'branch': s.branchId, 'warehouse': s.warehouseId};
            final pmap = (snap.hasData && snap.data!.length > 1) ? snap.data![1] : <String, String>{};
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('ID: ${s.id}'),
              Text('Usuario: ${names['user'] ?? s.userId}'),
              Text('Sucursal: ${names['branch'] ?? s.branchId}'),
              Text('Almacén: ${names['warehouse'] ?? s.warehouseId}'),
              // Show purchase date/time under warehouse
              Builder(builder: (ctx) {
                // Prefer createdAt, fallback to updatedAt. If both null, try to parse sale.id as epoch ms.
                String? raw = s.createdAt ?? s.updatedAt;
                DateTime? parsed;
                if (raw != null && raw.isNotEmpty) {
                  // attempt to parse raw timestamp
                  try {
                    if (RegExp(r'^\d+\u0000? ?$').hasMatch(raw)) {
                      final n = int.tryParse(raw) ?? 0;
                      parsed = (n > 9999999999) ? DateTime.fromMillisecondsSinceEpoch(n) : DateTime.fromMillisecondsSinceEpoch(n * 1000);
                    } else {
                      parsed = DateTime.tryParse(raw);
                    }
                  } catch (_) {
                    parsed = null;
                  }
                }
                // fallback: if still null, try to parse sale id as epoch ms
                if (parsed == null) {
                  try {
                    final nid = int.tryParse(s.id);
                    if (nid != null && nid > 1000000000000) {
                      parsed = DateTime.fromMillisecondsSinceEpoch(nid);
                    }
                  } catch (_) {}
                }
                String formatted = 'No disponible';
                if (parsed != null) {
                  try {
                    final df = DateFormat('dd/MM/yyyy HH:mm:ss');
                    formatted = df.format(parsed.toLocal());
                  } catch (_) {
                    formatted = parsed.toLocal().toString();
                  }
                }
                return Text('Fecha: $formatted');
              }),
              const SizedBox(height: 12),
              const Text('Items:'),
              if (s.items.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8.0), child: Text('No hay items en esta venta')),
              ...s.items.map((it) {
                final pname = pmap[it.productId] ?? it.productId;
                return ListTile(title: Text(pname), subtitle: Text('Cantidad: ${it.quantity}  Precio: ${it.price}'));
              }),
              const SizedBox(height: 12),
              Text('Total: ${s.total.toStringAsFixed(2)}'),
            ]);
          },
        ),
      ),
    );
  }
}
