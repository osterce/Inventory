import 'package:flutter/material.dart';
import '../../../../di.dart';
import '../../../../core/data/local/app_database.dart';
import 'package:intl/intl.dart';
import '../../../login/data/datasources/login_local_data_source.dart';
import 'package:flutter/services.dart';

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

    // Load branches once and build a map id->name for display
    Map<String, String> branchMap = {};
    try {
      final bl = await db.getAllBranches();
      for (final b in bl) {
        final id = b.id.toString();
        final name = b.name.toString();
        if (id.isNotEmpty) branchMap[id] = name.isNotEmpty ? name : id;
      }
    } catch (_) {}

    for (final r in rows) {
      final data = Map<String, dynamic>.from(r.data);
      final sid = (data['id']?.toString() ?? '').replaceAll("'", "''");
      final itemsRows = await db.customSelect("SELECT product_id, quantity, price FROM sale_items WHERE sale_id = '$sid'").get();
      final items = itemsRows.map((ir) => {'product_id': ir.data['product_id'], 'quantity': ir.data['quantity'], 'price': ir.data['price']}).toList();
      data['items'] = items;

      // Resolve branch name if possible
      try {
        final bid = data['branch_id']?.toString() ?? '';
        if (bid.isNotEmpty && branchMap.containsKey(bid)) {
          data['branch_name'] = branchMap[bid];
        } else {
          data['branch_name'] = bid.isNotEmpty ? bid : '—';
        }
      } catch (_) {
        data['branch_name'] = data['branch_id']?.toString() ?? '—';
      }

      // diagnostics removed

      // Parse created_at/updated_at or derive from id epoch for an effective date
      try {
        DateTime? parsed;
        final raw = data['created_at'] ?? data['updated_at'];
        if (raw != null) parsed = DateTime.tryParse(raw.toString());
        if (parsed == null) {
          final nid = int.tryParse(data['id']?.toString() ?? '');
          if (nid != null && nid > 1000000000000) parsed = DateTime.fromMillisecondsSinceEpoch(nid);
        }
        data['parsed_created_at'] = parsed; // may be null
      } catch (_) {
        data['parsed_created_at'] = null;
      }

      out.add(data);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ventas - Hoy')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _loadSalesForUser(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final rows = snap.data ?? [];
          if (rows.isEmpty) return const Center(child: Text('No hay ventas para este usuario'));

          // Compute summary: total and branch info (use resolved branch names)
          double totalSum = 0.0;
          final branchNames = <String>{};
          for (final row in rows) {
            try {
              totalSum += (row['total'] is num) ? (row['total'] as num).toDouble() : double.tryParse(row['total']?.toString() ?? '0') ?? 0.0;
            } catch (_) {}
            final bname = row['branch_name']?.toString() ?? '';
            if (bname.isNotEmpty) branchNames.add(bname);
          }
          final nfSummary = NumberFormat.currency(locale: 'es_BO', symbol: 'Bs ');
          // Determine effective report date from parsed_created_at values present in rows
          final dates = <DateTime>[];
          for (final r in rows) {
            final p = r['parsed_created_at'];
            if (p is DateTime) dates.add(p);
          }
          String summaryDate;
          if (dates.isEmpty) {
            summaryDate = DateFormat('dd/MM/yy').format(DateTime.now());
          } else {
            dates.sort();
            final first = dates.first;
            final last = dates.last;
            final fmt = DateFormat('dd/MM/yy');
            summaryDate = (first.year == last.year && first.month == last.month && first.day == last.day)
                ? fmt.format(first)
                : '${fmt.format(first)} - ${fmt.format(last)}';
          }
          final branchLabel = branchNames.isEmpty ? '—' : (branchNames.length == 1 ? branchNames.first : 'Varias sucursales');
          // diagnostics removed

          // Build a ListView with a summary card followed by the sale cards
          return ListView(
            children: [
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Resumen de ventas - $summaryDate', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(branchLabel, style: const TextStyle(color: Colors.black54)),
                    const SizedBox(height: 6),
                    Text('Total: ${nfSummary.format(totalSum)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
              const SizedBox(height: 6),
              // Then the list of sales
              ...rows.map((row) {
                final id = row['id']?.toString() ?? '';
                final total = row['total']?.toString() ?? '0';
                final items = row['items'] as List<dynamic>? ?? [];
                // Present sale as a card with a compact header and highlighted total
                final nf = NumberFormat.currency(locale: 'es_BO', symbol: 'Bs ');
                double totalValue = 0.0;
                try {
                  totalValue = (row['total'] is num) ? (row['total'] as num).toDouble() : double.tryParse(total) ?? 0.0;
                } catch (_) {}
                final totalFormatted = nf.format(totalValue);

                String dateStr = '';
                try {
                  final raw = row['created_at'] ?? row['updated_at'];
                  DateTime? parsed;
                  if (raw != null) parsed = DateTime.tryParse(raw.toString());
                  if (parsed == null) {
                    final nid = int.tryParse(row['id'].toString());
                    if (nid != null && nid > 1000000000000) parsed = DateTime.fromMillisecondsSinceEpoch(nid);
                  }
                  if (parsed != null) dateStr = '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}/${parsed.year}';
                } catch (_) {}

                final branchNameForRow = row['branch_name']?.toString() ?? '—';

                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (ctx) => SalesReportDetailScreen(saleId: id))),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(children: [
                        const CircleAvatar(radius: 20, child: Icon(Icons.receipt_long, size: 20)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Venta $id', style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 6),
                            Text('Items: ${items.length}${dateStr.isNotEmpty ? ' • $dateStr' : ''}${branchNameForRow != '—' ? ' • $branchNameForRow' : ''}', style: const TextStyle(color: Colors.black54, fontSize: 13)),
                          ]),
                        ),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(totalFormatted, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Theme.of(context).colorScheme.primary)),
                          const SizedBox(height: 6),
                          const Icon(Icons.chevron_right, color: Colors.black45)
                        ])
                      ]),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class SalesReportDetailScreen extends StatefulWidget {
  final String saleId;
  const SalesReportDetailScreen({required this.saleId, super.key});

  @override
  State<SalesReportDetailScreen> createState() => _SalesReportDetailScreenState();
}

class _SalesReportDetailScreenState extends State<SalesReportDetailScreen> {
  late Future<Map<String, dynamic>?> _futureSale;

  @override
  void initState() {
    super.initState();
    _futureSale = _loadSale(widget.saleId);
  }

  Future<void> _refresh() async {
    setState(() {
      _futureSale = _loadSale(widget.saleId);
    });
    await _futureSale;
  }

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

  String _formatDate(Map<String, dynamic> s) {
    try {
      final raw = s['created_at'] ?? s['updated_at'];
      DateTime? parsed;
      if (raw != null) parsed = DateTime.tryParse(raw.toString());
      if (parsed == null) {
        final nid = int.tryParse(s['id'].toString());
        if (nid != null && nid > 1000000000000) parsed = DateTime.fromMillisecondsSinceEpoch(nid);
      }
      if (parsed != null) {
        return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}/${parsed.year} ${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}:${parsed.second.toString().padLeft(2, '0')}';
      }
    } catch (_) {}
    return 'No disponible';
  }

  @override
  Widget build(BuildContext context) {
    final nf = NumberFormat.currency(locale: 'es_BO', symbol: 'Bs ');
    final messenger = ScaffoldMessenger.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de venta'), actions: [
        IconButton(
          icon: const Icon(Icons.copy),
          tooltip: 'Copiar detalles',
          onPressed: () async {
            try {
              final s = await _futureSale;
              if (s == null) return;
              final copyTxt = 'Venta ${s['id']} - Total: ${s['total'] ?? ''} - Usuario: ${s['user_name'] ?? s['user_id'] ?? ''}';
              await Clipboard.setData(ClipboardData(text: copyTxt));
              messenger.showSnackBar(const SnackBar(content: Text('Detalles copiados')));
            } catch (_) {}
          },
        )
      ]),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<Map<String, dynamic>?>(
          future: _futureSale,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            final s = snap.data;
            if (s == null) return const Center(child: Text('Venta no encontrada'));
            final items = (s['items'] as List).cast<Map<String, dynamic>>();

            // Prepare summaries
            double computedTotal = 0.0;
            int totalQuantity = 0;
            for (final it in items) {
              final qty = (it['quantity'] is num) ? (it['quantity'] as num).toInt() : int.tryParse(it['quantity']?.toString() ?? '0') ?? 0;
              final price = (it['price'] is num) ? (it['price'] as num).toDouble() : double.tryParse(it['price']?.toString() ?? '0') ?? 0.0;
              final subtotal = qty * price;
              computedTotal += subtotal;
              totalQuantity += qty;
              it['subtotal_formatted'] = nf.format(subtotal);
              it['price_formatted'] = nf.format(price);
            }
            final totalFormatted = nf.format(computedTotal);
            final dateStr = _formatDate(s);

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Venta ${s['id']}', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 6),
                          Text('Usuario: ${s['user_name'] ?? s['user_id'] ?? ''}'),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Chip(label: Text(s['payment_method'] ?? s['paymentMethod'] ?? 'Desconocido')),
                        const SizedBox(height: 8),
                        Text(dateStr, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                      ])
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  elevation: 1,
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Items', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final it = items[i];
                          final pname = it['product_name'] ?? it['product_id'];
                          final qty = it['quantity']?.toString() ?? '0';
                          final subtotalFmt = it['subtotal_formatted'] ?? nf.format(((int.tryParse(it['quantity']?.toString() ?? '0') ?? 0) * (double.tryParse(it['price']?.toString() ?? '0') ?? 0.0)));
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                            title: Text(pname),
                            subtitle: Text('Cantidad: $qty • Precio: ${it['price_formatted'] ?? ''}'),
                            trailing: Text(subtotalFmt, style: const TextStyle(fontWeight: FontWeight.w600)),
                          );
                        },
                      )
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('Total items: $totalQuantity'),
                  Text(totalFormatted, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.primary)),
                ])
              ]),
            );
          },
        ),
      ),
    );
  }
}
