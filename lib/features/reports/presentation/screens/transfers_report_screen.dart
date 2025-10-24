import 'package:flutter/material.dart';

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
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 300));
    // Transfers data not available in local schema; show an empty placeholder
    if (mounted) setState(() => _loading = false);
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
                        items: const [DropdownMenuItem(value: 'all', child: Text('Todos'))],
                        onChanged: (v) => setState(() => _origin = v ?? 'all'),
                        decoration: const InputDecoration(labelText: 'Origen'),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _destination,
                        items: const [DropdownMenuItem(value: 'all', child: Text('Todos'))],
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
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: const [
                      Text('Transferencias encontradas', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Text('No hay registros de transferencias en la base de datos local.'),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
