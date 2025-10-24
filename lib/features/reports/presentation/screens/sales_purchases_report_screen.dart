import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:inventory/core/data/local/app_database.dart';
import 'package:inventory/di.dart';
import 'package:inventory/core/data/sync/sync_service.dart';

class SalesPurchasesReportScreen extends StatefulWidget {
  const SalesPurchasesReportScreen({super.key});

  @override
  State<SalesPurchasesReportScreen> createState() => _SalesPurchasesReportScreenState();
}

class _SalesPurchasesReportScreenState extends State<SalesPurchasesReportScreen> {
  DateTime? _from;
  DateTime? _to;
  String _branchId = 'all';
  bool _loading = false;
  bool _syncing = false;
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, String>> _branches = [
    {'id': 'all', 'name': 'Todas las sucursales'}
  ];

  final _fmt = NumberFormat.simpleCurrency(locale: 'es', name: '');

  Future<void> _pickFrom() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: _from ?? now, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (picked != null) setState(() => _from = picked);
  }

  Future<void> _pickTo() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: _to ?? now, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (picked != null) setState(() => _to = picked);
  }

  Future<void> _runReport() async {
    setState(() {
      _loading = true;
      _rows = [];
    });
    try {
      debugPrint('[reports] Running sales/purchases report with from=$_from to=$_to branch=$_branchId');
      final db = sl.get<AppDatabase>();
      final fromStr = _from != null ? DateFormat('yyyy-MM-dd').format(_from!) : null;
      final toStr = _to != null ? DateFormat('yyyy-MM-dd').format(_to!) : null;
      final branchCond = (_branchId == 'all') ? "" : "AND branch_id = '${_branchId.replaceAll("'", "''")}'";
      final whereParts = <String>[];
      if (fromStr != null) {
        whereParts.add("((created_at IS NOT NULL AND date(created_at) >= '$fromStr') OR (updated_at IS NOT NULL AND date(updated_at) >= '$fromStr') OR (trim(id) <> '' AND date(datetime(CAST(id AS INTEGER)/1000, 'unixepoch')) >= '$fromStr'))");
      }
      if (toStr != null) {
        whereParts.add("((created_at IS NOT NULL AND date(created_at) <= '$toStr') OR (updated_at IS NOT NULL AND date(updated_at) <= '$toStr') OR (trim(id) <> '' AND date(datetime(CAST(id AS INTEGER)/1000, 'unixepoch')) <= '$toStr'))");
      }
      var whereSql = whereParts.isNotEmpty ? 'WHERE ' + whereParts.join(' AND ') : '';
      if (whereSql.isEmpty && branchCond.isNotEmpty) {
        whereSql = 'WHERE 1=1';
      }
      if (branchCond.isNotEmpty) {
        whereSql = (whereSql.isEmpty ? 'WHERE 1=1' : whereSql) + ' $branchCond';
      }
      final sql = "SELECT id, user_id, branch_id, total, status, created_at FROM sales $whereSql ORDER BY created_at DESC LIMIT 1000";
      debugPrint('[reports] SQL: $sql');
      final rows = await db.customSelect(sql).get();
      final mapped = rows.map((r) => r.data).toList();
      debugPrint('[reports] Rows returned: ${mapped.length}');
      if (mapped.isEmpty) {
        // Run diagnostic queries to help debugging why no rows were returned
        try {
          final countSql = "SELECT COUNT(*) as cnt FROM sales ${whereSql.replaceAll(RegExp(r"AND branch_id = '.*?'"), '')}";
          final countRows = await db.customSelect(countSql).get();
          final totalInRange = (countRows.isNotEmpty ? (countRows.first.data['cnt'] as num?)?.toInt() : null) ?? 0;
          debugPrint('[reports] Diagnostic: total sales in date range (ignoring branch filter): $totalInRange');

          final sampleSql = "SELECT id, branch_id, created_at FROM sales WHERE date(created_at) >= '${fromStr ?? '0000-01-01'}' AND date(created_at) <= '${toStr ?? '9999-12-31'}' ORDER BY created_at DESC LIMIT 10";
          final sampleRows = await db.customSelect(sampleSql).get();
          debugPrint('[reports] Diagnostic: sample rows (up to 10):');
          for (final r in sampleRows) {
            debugPrint('  -> ${r.data}');
          }

          final branchesSql = "SELECT DISTINCT branch_id FROM sales WHERE branch_id IS NOT NULL AND branch_id <> '' ORDER BY branch_id LIMIT 20";
          final branchesRows = await db.customSelect(branchesSql).get();
          debugPrint('[reports] Diagnostic: distinct branch_id values (up to 20): ${branchesRows.map((r) => r.data['branch_id']).toList()}');

          // Check if the selected branch exists in branches table
          final bid = _branchId.replaceAll("'", "''");
          final checkBranchSql = "SELECT id, name FROM branches WHERE id = '$bid' LIMIT 1";
          final cb = await db.customSelect(checkBranchSql).get();
          debugPrint('[reports] Diagnostic: branch lookup for id=$_branchId -> ${cb.isNotEmpty ? cb.first.data : 'NOT FOUND'}');
        } catch (dx) {
          debugPrint('[reports] Diagnostic queries failed: $dx');
        }
        try {
          final totalAllSql = "SELECT COUNT(*) as cnt FROM sales";
          final allCountRows = await db.customSelect(totalAllSql).get();
          final totalAll = (allCountRows.isNotEmpty ? (allCountRows.first.data['cnt'] as num?)?.toInt() : null) ?? 0;
          debugPrint('[reports] Diagnostic: total sales overall: $totalAll');

          final anySampleSql = "SELECT id, branch_id, created_at FROM sales ORDER BY created_at DESC LIMIT 10";
          final anySampleRows = await db.customSelect(anySampleSql).get();
          debugPrint('[reports] Diagnostic: any sample rows (up to 10):');
          for (final r in anySampleRows) {
            debugPrint('  => ${r.data}');
          }

          final itemsSql = "SELECT COUNT(*) as cnt FROM sale_items";
          final itemsCount = await db.customSelect(itemsSql).get();
          final totalItems = (itemsCount.isNotEmpty ? (itemsCount.first.data['cnt'] as num?)?.toInt() : null) ?? 0;
          debugPrint('[reports] Diagnostic: total sale_items rows: $totalItems');
        } catch (dx) {
          debugPrint('[reports] Additional diagnostic queries failed: $dx');
        }
        try {
          final branchCountsSql = "SELECT branch_id, COUNT(*) as cnt FROM sales GROUP BY branch_id ORDER BY cnt DESC";
          final branchCountsRows = await db.customSelect(branchCountsSql).get();
          final bc = branchCountsRows.map((r) => {'branch_id': r.data['branch_id'], 'count': r.data['cnt']}).toList();
          debugPrint('[reports] Diagnostic: sales count per branch: $bc');
        } catch (dx) {
          debugPrint('[reports] Branch counts diagnostic failed: $dx');
        }
  // Additional branch-specific diagnostics: try trimmed equality, LIKE and numeric cast
        try {
          final bid = _branchId.replaceAll("'", "''");
          final trimSql = "SELECT id, branch_id, created_at FROM sales WHERE trim(branch_id) = '$bid' LIMIT 10";
          final trimRows = await db.customSelect(trimSql).get();
          debugPrint('[reports] Diagnostic: trim(branch_id) = $bid -> ${trimRows.map((r) => r.data).toList()}');

          final likeSql = "SELECT id, branch_id, created_at FROM sales WHERE branch_id LIKE '%${bid.substring(bid.length - 6)}%' LIMIT 10";
          final likeRows = await db.customSelect(likeSql).get();
          debugPrint('[reports] Diagnostic: branch_id LIKE (suffix) -> ${likeRows.map((r) => r.data).toList()}');

          // Try numeric comparison (if branch_id stored as integer-like)
          int? bidNum;
          try {
            bidNum = int.parse(bid);
          } catch (_) {
            bidNum = null;
          }
          if (bidNum != null) {
            final numSql = "SELECT id, branch_id, created_at FROM sales WHERE CAST(branch_id AS INTEGER) = $bidNum LIMIT 10";
            final numRows = await db.customSelect(numSql).get();
            debugPrint('[reports] Diagnostic: numeric compare -> ${numRows.map((r) => r.data).toList()}');
          }
        } catch (dx) {
          debugPrint('[reports] Branch-specific diagnostics failed: $dx');
        }

        // If no rows were found locally for a specific branch, offer the user
        // a quick way to force a sync so server-side data can be pulled.
        if (mounted && _branchId != 'all') {
          try {
            final scaffold = ScaffoldMessenger.of(context);
            scaffold.showSnackBar(SnackBar(
              content: const Text('No se encontraron ventas locales para la sucursal seleccionada.'),
              action: SnackBarAction(
                label: 'Forzar sync',
                onPressed: () {
                  if (!_syncing) _forceSync();
                },
              ),
              duration: const Duration(seconds: 8),
            ));
          } catch (_) {
            // ignore snackbar failures
          }
        }
      }
      setState(() => _rows = mapped);
    } catch (e, st) {
      // Log error for debugging
      debugPrint('[reports] Error running report: $e');
      debugPrint(st.toString());
      // Also show a SnackBar so the user sees the error
      try {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error generando reporte: ${e.toString()}')));
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forceSync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    final scaffold = ScaffoldMessenger.of(context);
    debugPrint('[reports] Forcing sync...');
    try {
      await sl.get<SyncService>().syncRemoteToLocal().timeout(const Duration(seconds: 60));
      debugPrint('[reports] Sync finished successfully');
      if (mounted) scaffold.showSnackBar(const SnackBar(content: Text('Sincronización completada')));
      // After sync, try to run the report again
      await _runReport();
    } on Exception catch (e) {
      debugPrint('[reports] Sync failed: $e');
      if (mounted) scaffold.showSnackBar(SnackBar(content: Text('Error sincronizando: ${e.toString()}')));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _loadBranches() async {
    try {
      final db = sl.get<AppDatabase>();
      final list = await db.getAllBranches();
      final mapped = <Map<String, String>>[
        {'id': 'all', 'name': 'Todas las sucursales'}
      ];
      for (final b in list) {
        final id = b.id.toString();
        final name = b.name.toString();
        if (id.isNotEmpty) mapped.add({'id': id, 'name': name.isNotEmpty ? name : id});
      }
      if (mounted) setState(() => _branches = mapped);
    } catch (_) {
      // ignore errors and leave default
    }
  }

  @override
  void initState() {
    super.initState();
    _loadBranches();
  }

  @override
  Widget build(BuildContext context) {
    final fromLabel = _from != null ? DateFormat.yMd().format(_from!) : 'Desde';
    final toLabel = _to != null ? DateFormat.yMd().format(_to!) : 'Hasta';

    return Scaffold(
      appBar: AppBar(title: const Text('Ventas y Compras')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _runReport,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Filtros', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(child: OutlinedButton(onPressed: _pickFrom, child: Text(fromLabel))),
                        const SizedBox(width: 8),
                        Expanded(child: OutlinedButton(onPressed: _pickTo, child: Text(toLabel))),
                      ]),
                      const SizedBox(height: 8),
                      // Branch selector (basic): use 'All' currently
                      DropdownButtonFormField<String>(
                        value: _branchId,
                        items: _branches
                            .map((b) => DropdownMenuItem(value: b['id'], child: Text(b['name'] ?? b['id']!)))
                            .toList(),
                        onChanged: (v) => setState(() => _branchId = v ?? 'all'),
                        decoration: const InputDecoration(labelText: 'Sucursal'),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _runReport,
                              icon: const Icon(Icons.search),
                              label: const Text('Generar reporte'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_loading) const Center(child: CircularProgressIndicator()),
              if (!_loading) ...[
                Card(
                  child: ListTile(
                    title: Text('Resultados (${_rows.length})'),
                    subtitle: Text('Mostrando ventas encontradas'),
                  ),
                ),
                const SizedBox(height: 8),
                ..._rows.map((r) {
                  final total = (r['total'] as num?)?.toDouble() ?? 0.0;
                  final created = r['created_at'] as String? ?? '';
                  final id = r['id'] as String? ?? '';
                  final status = r['status'] as String? ?? '';
                  return Card(
                    child: ListTile(
                      title: Text('Venta $id'),
                      subtitle: Text('${r['branch_id'] ?? ''} • ${status} • ${created.split(' ').first}'),
                      trailing: Text(_fmt.format(total)),
                    ),
                  );
                }).toList(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
