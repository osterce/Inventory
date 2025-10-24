import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:inventory/core/data/local/app_database.dart';
import 'package:inventory/di.dart';

class GlobalSalesTodayScreen extends StatefulWidget {
  const GlobalSalesTodayScreen({super.key});

  @override
  State<GlobalSalesTodayScreen> createState() => _GlobalSalesTodayScreenState();
}

class _GlobalSalesTodayScreenState extends State<GlobalSalesTodayScreen> {
  bool _loading = false;
  List<Map<String, dynamic>> _rows = [];
  double _total = 0.0;
  final _fmt = NumberFormat.simpleCurrency(locale: 'es', name: '');
  String _branchId = 'all';
  List<Map<String, String>> _branches = [
    {'id': 'all', 'name': 'Todas las sucursales'}
  ];

  Future<void> _loadToday() async {
    setState(() {
      _loading = true;
      _rows = [];
      _total = 0.0;
    });
    try {
      final db = sl.get<AppDatabase>();
      final today = DateTime.now();
      final dateStr = DateFormat('yyyy-MM-dd').format(today);
      var where = "date(created_at) = '$dateStr'";
      if (_branchId != 'all') {
        final bid = _branchId.replaceAll("'", "''");
        where += " AND branch_id = '$bid'";
      }
      final sql = "SELECT id, user_id, branch_id, total, status, created_at FROM sales WHERE $where ORDER BY created_at DESC";
      final rows = await db.customSelect(sql).get();
      final data = rows.map((r) => r.data).toList();
      var sum = 0.0;
      for (final r in data) {
        sum += (r['total'] as num?)?.toDouble() ?? 0.0;
      }
      if (mounted) {
        setState(() {
          _rows = data;
          _total = sum;
        });
      }
    } catch (e) {
      // ignore
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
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
      if (mounted) {
        setState(() {
          _branches = mapped;
        });
      }
    } catch (_) {
      // ignore and keep default
    }
  }

  @override
  void initState() {
    super.initState();
    _loadBranches();
    _loadToday();
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat.yMMMMd('es').format(DateTime.now());
    return Scaffold(
      appBar: AppBar(title: const Text('Ventas - Hoy')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadToday,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('Resumen de ventas - $dateStr', style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    // Branch filter row
                    Row(children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _branchId,
                          items: _branches.map((b) => DropdownMenuItem(value: b['id'], child: Text(b['name'] ?? b['id']!))).toList(),
                          onChanged: (v) => setState(() => _branchId = v ?? 'all'),
                          decoration: const InputDecoration(labelText: 'Sucursal'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(onPressed: _loadToday, child: const Text('Aplicar'))
                    ]),
                    const SizedBox(height: 8),
                    Text('Ventas encontradas: ${_rows.length}'),
                    const SizedBox(height: 8),
                    Text('Total: ${_fmt.format(_total)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              if (_loading) const Center(child: CircularProgressIndicator()),
              if (!_loading && _rows.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: const [
                      Text('Detalle de ventas', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Text('No se han registrado ventas hoy.'),
                    ]),
                  ),
                ),
              if (!_loading && _rows.isNotEmpty) ..._rows.map((r) {
                final total = (r['total'] as num?)?.toDouble() ?? 0.0;
                final created = r['created_at'] as String? ?? '';
                final id = r['id'] as String? ?? '';
                final status = r['status'] as String? ?? '';
                return Card(
                  child: ListTile(
                    title: Text('Venta $id'),
                    subtitle: Text('${r['branch_id'] ?? ''} • $status • ${created.split(' ').first}'),
                    trailing: Text(_fmt.format(total)),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
