import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:inventory/di.dart';
import '../../../../core/data/local/app_database.dart' show AppDatabase;

// Transfers report: query local `transfers` table and display results

class TransfersReportScreen extends StatefulWidget {
  const TransfersReportScreen({super.key});

  @override
  State<TransfersReportScreen> createState() => _TransfersReportScreenState();
}

class _TransfersReportScreenState extends State<TransfersReportScreen> {
  DateTime? _from;
  DateTime? _to;
  String _origin = 'all';
  String _destination = 'all';
  bool _loading = false;
  List<Map<String, dynamic>> _results = [];
  // cached warehouses for the dropdowns
  List<Map<String, String>> _warehouses = [];

  Future<void> _pickFrom() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: _from ?? now, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (picked != null) {
      setState(() {
        _from = picked;
      });
    }
  }

  Future<void> _pickTo() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: _to ?? now, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (picked != null) {
      setState(() {
        _to = picked;
      });
    }
  }

  Future<void> _runReport() async {
    setState(() => _loading = true);
    try {
      final db = sl.get<AppDatabase>();
      // Build where clauses
      final clauses = <String>[];
      if (_from != null) {
        final fromIso = _from!.toUtc().toIso8601String();
        clauses.add("created_at >= '$fromIso'");
      }
      if (_to != null) {
        // include the whole day by adding 1 day to to
        final toInclusive = _to!.add(const Duration(days: 1)).toUtc().toIso8601String();
        clauses.add("created_at < '$toInclusive'");
      }
      if (_origin != 'all') {
        clauses.add("from_warehouse_id = '${_origin.replaceAll("'", "''")}'");
      }
      if (_destination != 'all') {
        clauses.add("to_warehouse_id = '${_destination.replaceAll("'", "''")}'");
      }
      final where = clauses.isNotEmpty ? 'WHERE ${clauses.join(' AND ')}' : '';
      final sql = 'SELECT id, product_id, from_warehouse_id, to_warehouse_id, quantity, user_id, remote_id, created_at FROM transfers $where ORDER BY created_at DESC';
      final rows = await db.customSelect(sql).get();
      // Resolve related names (product, warehouses, user) to make display easier
      final List<Map<String, dynamic>> tmp = [];
      for (final r in rows) {
        final data = Map<String, dynamic>.from(r.data);
        try {
          final pid = data['product_id']?.toString() ?? '';
          final pw = await db.customSelect("SELECT name FROM products WHERE id = '${pid.replaceAll("'", "''")}' LIMIT 1").get();
          if (pw.isNotEmpty) {
            data['product_name'] = (pw.first.data['name'] as String?) ?? pid;
          }
        } catch (_) {
          data['product_name'] = data['product_id']?.toString() ?? '';
        }
        try {
          final fid = data['from_warehouse_id']?.toString() ?? '';
          final fw = await db.customSelect("SELECT name FROM warehouses WHERE id = '${fid.replaceAll("'", "''")}' LIMIT 1").get();
          if (fw.isNotEmpty) {
            data['from_name'] = (fw.first.data['name'] as String?) ?? fid;
          }
        } catch (_) {
          data['from_name'] = data['from_warehouse_id']?.toString() ?? '';
        }
        try {
          final tid = data['to_warehouse_id']?.toString() ?? '';
          final tw = await db.customSelect("SELECT name FROM warehouses WHERE id = '${tid.replaceAll("'", "''")}' LIMIT 1").get();
          if (tw.isNotEmpty) {
            data['to_name'] = (tw.first.data['name'] as String?) ?? tid;
          }
        } catch (_) {
          data['to_name'] = data['to_warehouse_id']?.toString() ?? '';
        }
        try {
          final uid = data['user_id']?.toString() ?? '';
          if (uid.isNotEmpty) {
            final u = await db.customSelect("SELECT name FROM users WHERE id = '${uid.replaceAll("'", "''")}' LIMIT 1").get();
            if (u.isNotEmpty) {
              data['user_name'] = (u.first.data['name'] as String?) ?? uid;
            } else {
              data['user_name'] = uid;
            }
          } else {
            data['user_name'] = '';
          }
        } catch (_) {
          data['user_name'] = data['user_id']?.toString() ?? '';
        }
        tmp.add(data);
      }
      _results = tmp;
    } catch (e) {
      _results = [];
    }
    if (mounted) {
      setState(() {
        _loading = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _loadWarehouses();
  }

  Future<void> _loadWarehouses() async {
    try {
      final db = sl.get<AppDatabase>();
      final rows = await db.customSelect("SELECT id, name FROM warehouses ORDER BY name").get();
    final list = rows
      .map((r) => {
        'id': (r.data['id'] ?? '').toString(),
        'name': (r.data['name'] ?? '').toString(),
        })
      .where((m) => (m['id'] ?? '').isNotEmpty)
      .toList();
    if (mounted) {
      setState(() {
        _warehouses = list;
      });
    }
    } catch (_) {
      if (mounted) {
        setState(() {
          _warehouses = [];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fromLabel = _from != null ? '${_from!.year}-${_from!.month}-${_from!.day}' : 'Desde';
    final toLabel = _to != null ? '${_to!.year}-${_to!.month}-${_to!.day}' : 'Hasta';

    return Scaffold(
      appBar: AppBar(title: const Text('Transferencias')),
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
                      DropdownButtonFormField<String>(
                        value: _origin,
                        items: [
                          const DropdownMenuItem(value: 'all', child: Text('Todos')),
              ..._warehouses
                .where((w) => (w['id'] ?? '').isNotEmpty)
                .map((w) => DropdownMenuItem<String>(value: w['id'] ?? '', child: Text(w['name'] ?? ''))),
                        ],
                        onChanged: (v) => setState(() => _origin = v ?? 'all'),
                        decoration: const InputDecoration(labelText: 'Origen'),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _destination,
                        items: [
                          const DropdownMenuItem(value: 'all', child: Text('Todos')),
              ..._warehouses
                .where((w) => (w['id'] ?? '').isNotEmpty)
                .map((w) => DropdownMenuItem<String>(value: w['id'] ?? '', child: Text(w['name'] ?? ''))),
                        ],
                        onChanged: (v) => setState(() => _destination = v ?? 'all'),
                        decoration: const InputDecoration(labelText: 'Destino'),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _runReport,
                        icon: const Icon(Icons.search),
                        label: const Text('Generar reporte'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_loading) const Center(child: CircularProgressIndicator()),
              if (!_loading)
                _results.isEmpty
                    ? Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: const [
                            Text('Transferencias encontradas', style: TextStyle(fontWeight: FontWeight.bold)),
                            SizedBox(height: 8),
                            Text('No hay registros de transferencias en la base de datos local.'),
                          ]),
                        ),
                      )
                    : Column(
                        children: _results.map((r) {
                          final productId = r['product_id']?.toString() ?? '';
                          final productName = r['product_name']?.toString() ?? productId;
                          final fromWh = r['from_warehouse_id']?.toString() ?? '';
                          final fromName = r['from_name']?.toString() ?? fromWh;
                          final toWh = r['to_warehouse_id']?.toString() ?? '';
                          final toName = r['to_name']?.toString() ?? toWh;
                          final qty = r['quantity']?.toString() ?? '';
                          final userId = r['user_id']?.toString() ?? '';
                          final userName = r['user_name']?.toString() ?? userId;
                          final createdAt = r['created_at']?.toString() ?? '';
                          // Build a user-friendly date and subtitle. Keep defensive parsing.
                          String formattedDate = '';
                          if (createdAt.isNotEmpty) {
                            try {
                              final dt = DateTime.parse(createdAt).toLocal();
                              formattedDate = DateFormat.yMMMd().format(dt);
                            } catch (_) {
                              // fallback to simple ISO date part
                              formattedDate = createdAt.split('T').first;
                            }
                          }

                          final displayUser = userName.isNotEmpty ? userName : 'N/A';

                          return Card(
                            child: ListTile(
                              title: Text('Producto: $productName'),
                              subtitle: Text('Cantidad: $qty\nDe: $fromName → A: $toName\nUsuario: $displayUser\nFecha: $formattedDate'),
                              isThreeLine: true,
                            ),
                          );
                        }).toList(),
                      ),
            ],
          ),
        ),
      ),
    );
  }
}
