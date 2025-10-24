import 'package:flutter/material.dart';
import '../../../../di.dart';
import '../../../../core/data/local/app_database.dart';
import 'package:intl/intl.dart';
import '../../../login/data/datasources/login_local_data_source.dart';

class SalesReportScreen extends StatefulWidget {
  const SalesReportScreen({super.key});

  @override
  State<SalesReportScreen> createState() => _SalesReportScreenState();
}

class _SalesReportScreenState extends State<SalesReportScreen> {
  Future<List<Map<String, dynamic>>> _loadSalesForUser() async {
    // get cached user id from the login local datasource registered in DI
    String? userId;
    try {
      userId = await sl.get<LoginLocalDataSource>().getCachedUserId();
    } catch (_) {
      userId = null;
    }

    final db = sl.get<AppDatabase>();
    final List<Map<String, dynamic>> out = [];
    if (userId == null) return out;
    final rows = await db.customSelect("SELECT * FROM sales WHERE user_id = '${userId.replaceAll("'", "''")}' ORDER BY created_at DESC").get();
    for (final r in rows) {
      final data = Map<String, dynamic>.from(r.data);
      final sid = (data['id']?.toString() ?? '').replaceAll("'", "''");
      final itemsRows = await db.customSelect("SELECT product_id, quantity, price FROM sale_items WHERE sale_id = '$sid'").get();
      final items = itemsRows.map((ir) => {'product_id': ir.data['product_id'], 'quantity': ir.data['quantity'], 'price': ir.data['price']}).toList();
      data['items'] = items;
      out.add(data);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de ventas')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _loadSalesForUser(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final rows = snap.data ?? [];
          if (rows.isEmpty) return const Center(child: Text('No hay ventas para este usuario'));
          return ListView.builder(
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final row = rows[i];
              final id = row['id']?.toString() ?? '';
              final total = row['total']?.toString() ?? '0';
              final items = row['items'] as List<dynamic>? ?? [];
              return ListTile(
                title: Text('Venta $id'),
                subtitle: Text('Total: $total - Items: ${items.length}'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (ctx) => SalesReportDetailScreen(saleId: id))),
              );
            },
          );
        },
      ),
    );
  }
}

class SalesReportDetailScreen extends StatelessWidget {
  final String saleId;
  const SalesReportDetailScreen({required this.saleId, super.key});

  Future<Map<String, dynamic>?> _loadSale(String id) async {
    final db = sl.get<AppDatabase>();
    final sid = id.replaceAll("'", "''");
    final rows = await db.customSelect("SELECT * FROM sales WHERE id = '$sid'").get();
    if (rows.isEmpty) return null;
    final data = Map<String, dynamic>.from(rows.first.data);
    // load items
    final itemsRows = await db.customSelect("SELECT product_id, quantity, price FROM sale_items WHERE sale_id = '$sid'").get();
    final items = itemsRows.map((ir) => {'product_id': ir.data['product_id']?.toString() ?? '', 'quantity': ir.data['quantity'], 'price': ir.data['price']}).toList();
    data['items'] = items;

    // resolve user
    try {
      final u = await db.getUserById(data['user_id']?.toString() ?? '');
      if (u != null) {
        data['user_name'] = (u.name != null && u.name!.isNotEmpty) ? u.name : u.email;
      }
    } catch (_) {}

    // resolve branch
    try {
      final branches = await db.getAllBranches();
      for (final br in branches) {
        if (br.id == data['branch_id']) {
          data['branch_name'] = br.name;
          break;
        }
      }
    } catch (_) {}

    // resolve warehouse
    try {
      final w = await db.getWarehouseByIdRaw(data['warehouse_id']?.toString() ?? '');
      if (w != null) data['warehouse_name'] = w['name']?.toString() ?? data['warehouse_id'];
    } catch (_) {}

    // resolve product names for items
    try {
      final ids = (items as List).map((it) => it['product_id'] as String).where((e) => e.isNotEmpty).toSet().toList();
      if (ids.isNotEmpty) {
        final quoted = ids.map((id) => "'${id.replaceAll("'", "''")}'").join(',');
        final prow = await db.customSelect('SELECT id, name FROM products WHERE id IN ($quoted)').get();
        final pmap = <String, String>{};
        for (final r in prow) {
          final pid = r.data['id']?.toString() ?? '';
          final name = r.data['name']?.toString() ?? pid;
          if (pid.isNotEmpty) pmap[pid] = name;
        }
        for (final it in items) {
          it['product_name'] = pmap[it['product_id']] ?? it['product_id'];
        }
      }
    } catch (_) {}

    return data;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de venta')),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _loadSale(saleId),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final s = snap.data;
          if (s == null) return const Center(child: Text('Venta no encontrada'));
          final items = (s['items'] as List).cast<Map<String, dynamic>>();
          // parse date
          String formatted = 'No disponible';
          try {
            final raw = s['created_at'] ?? s['updated_at'];
            DateTime? parsed;
            if (raw != null) parsed = DateTime.tryParse(raw.toString());
            if (parsed == null) {
              final nid = int.tryParse(s['id'].toString());
              if (nid != null && nid > 1000000000000) parsed = DateTime.fromMillisecondsSinceEpoch(nid);
            }
            if (parsed != null) formatted = '${parsed.day.toString().padLeft(2,'0')}/${parsed.month.toString().padLeft(2,'0')}/${parsed.year} ${parsed.hour.toString().padLeft(2,'0')}:${parsed.minute.toString().padLeft(2,'0')}:${parsed.second.toString().padLeft(2,'0')}';
          } catch (_) {}

          // Prepare currency formatter and computed summaries
          final nf = NumberFormat.currency(locale: 'es_BO', symbol: 'Bs ');
          double computedTotal = 0.0;
          int totalQuantity = 0;
          final distinctIds = <String>{};
          for (final it in items) {
            final qty = (it['quantity'] is num) ? (it['quantity'] as num).toInt() : int.tryParse(it['quantity']?.toString() ?? '0') ?? 0;
            final price = (it['price'] is num) ? (it['price'] as num).toDouble() : double.tryParse(it['price']?.toString() ?? '0') ?? 0.0;
            final subtotal = qty * price;
            computedTotal += subtotal;
            totalQuantity += qty;
            distinctIds.add((it['product_id'] ?? '').toString());
            // store formatted subtotal for display
            it['subtotal_formatted'] = nf.format(subtotal);
            it['price_formatted'] = nf.format(price);
          }

          final totalFormatted = nf.format(computedTotal);

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Usuario: ${s['user_name'] ?? s['user_id'] ?? ''}'),
              Text('Sucursal: ${s['branch_name'] ?? s['branch_id'] ?? ''}'),
              Text('Almacén: ${s['warehouse_name'] ?? s['warehouse_id'] ?? ''}'),
              Text('Método de pago: ${s['payment_method'] ?? s['paymentMethod'] ?? 'Desconocido'}'),
              Text('Fecha: $formatted'),
              const SizedBox(height: 12),
              const Text('Items:'),
              const SizedBox(height: 8),
              // Use shrinkWrap list so it takes only the needed space and Total appears right after
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                itemBuilder: (ctx, i) {
                  final it = items[i];
                  final pname = it['product_name'] ?? it['product_id'];
                  final qty = it['quantity']?.toString() ?? '0';
                  final subtotalFmt = it['subtotal_formatted'] ?? nf.format(((int.tryParse(it['quantity']?.toString() ?? '0') ?? 0) * (double.tryParse(it['price']?.toString() ?? '0') ?? 0.0)));
                  return ListTile(
                    title: Text(pname),
                    subtitle: Text('Cantidad: $qty'),
                    trailing: Text(subtotalFmt),
                    dense: true,
                    visualDensity: const VisualDensity(vertical: -2),
                  );
                },
              ),// Summary
              Text('Total items: $totalQuantity'),
              const SizedBox(height: 8),
              Text('Total: $totalFormatted', style: Theme.of(context).textTheme.titleSmall),
            ]),
          );
        },
      ),
    );
  }
}
