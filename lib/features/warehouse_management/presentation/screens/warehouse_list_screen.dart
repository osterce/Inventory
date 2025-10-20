import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:inventory/di.dart';
import 'package:inventory/features/branch_management/domain/use_cases/get_branches.dart';
import 'package:inventory/features/branch_management/domain/entities/branch.dart' as branch_entity;
import '../bloc/warehouse_bloc.dart';
import '../bloc/warehouse_event.dart';
import '../bloc/warehouse_state.dart';
import '../../domain/entities/warehouse.dart';

class WarehouseListScreen extends StatelessWidget {
  final String? branchId;
  const WarehouseListScreen({super.key, this.branchId});

  @override
  Widget build(BuildContext context) {
    context.read<WarehouseBloc>().add(LoadWarehouses(branchId: branchId));
    return Scaffold(
      appBar: AppBar(title: const Text('Almacenes')),
      body: BlocBuilder<WarehouseBloc, WarehouseState>(builder: (context, state) {
        if (state is WarehouseLoading) return const Center(child: CircularProgressIndicator());
        if (state is WarehouseLoaded) {
          final list = state.warehouses;
          return ListView.builder(
            itemCount: list.length,
            itemBuilder: (context, i) {
              final w = list[i];
                  return ListTile(
                title: Text(w.name),
                subtitle: Text(w.description ?? ''),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () {
                      Navigator.of(context).pushNamed('/warehouses/new', arguments: w);
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () {
                      context.read<WarehouseBloc>().add(DeleteWarehouseEvent(w.id));
                    },
                  ),
                ]),
                onTap: () => Navigator.of(context).pushNamed('/warehouses/detail', arguments: w),
              );
            },
          );
        }
        if (state is WarehouseOperationFailure) return Center(child: Text('Error: ${state.message}'));
        return const SizedBox.shrink();
      }),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).pushNamed('/warehouses/new'),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class WarehouseFormScreen extends StatefulWidget {
  final Warehouse? warehouse;
  const WarehouseFormScreen({super.key, this.warehouse});

  @override
  State<WarehouseFormScreen> createState() => _WarehouseFormScreenState();
}

class _WarehouseFormScreenState extends State<WarehouseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameC;
  late TextEditingController _descC;
  String? _selectedBranchId;
  List<branch_entity.Branch> _branches = [];
  bool _loadingBranches = false;

  @override
  void initState() {
    super.initState();
    _nameC = TextEditingController(text: widget.warehouse?.name ?? '');
    _descC = TextEditingController(text: widget.warehouse?.description ?? '');
    _selectedBranchId = widget.warehouse?.branchId;
    _loadBranches();
  }

  Future<void> _loadBranches() async {
    setState(() => _loadingBranches = true);
    try {
      final res = await sl.get<GetBranches>().call();
      res.fold((f) {
        // ignore: avoid_print
        print('Failed to load branches: \\${f.message}');
      }, (list) {
        setState(() {
          _branches = list.cast<branch_entity.Branch>();
          // If no branch selected yet, pick first
          if ((_selectedBranchId == null || _selectedBranchId!.isEmpty) && _branches.isNotEmpty) {
            _selectedBranchId = _branches.first.id;
          }
        });
      });
    } catch (_) {}
    setState(() => _loadingBranches = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.warehouse == null ? 'Nuevo almacén' : 'Editar almacén')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(children: [
            TextFormField(controller: _nameC, decoration: const InputDecoration(labelText: 'Nombre'), validator: (v) => v == null || v.isEmpty ? 'Requerido' : null),
            TextFormField(controller: _descC, decoration: const InputDecoration(labelText: 'Descripción')),
            const SizedBox(height: 8),
            _loadingBranches
                ? const CircularProgressIndicator()
                : DropdownButtonFormField<String>(
                    value: _selectedBranchId,
                    decoration: const InputDecoration(labelText: 'Sucursal'),
                    items: _branches
                        .map((b) => DropdownMenuItem<String>(value: b.id, child: Text(b.name)))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedBranchId = v),
                    validator: (v) => v == null || v.isEmpty ? 'Seleccione una sucursal' : null,
                  ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                if (!_formKey.currentState!.validate()) return;
                final id = widget.warehouse?.id ?? DateTime.now().millisecondsSinceEpoch.toString();
                final wh = Warehouse(id: id, name: _nameC.text, description: _descC.text, branchId: _selectedBranchId ?? '');
                if (widget.warehouse == null) {
                  context.read<WarehouseBloc>().add(CreateWarehouseEvent(wh));
                } else {
                  context.read<WarehouseBloc>().add(UpdateWarehouseEvent(wh));
                }
                Navigator.pop(context);
              },
              child: const Text('Guardar'),
            )
          ]),
        ),
      ),
    );
  }
}

class WarehouseDetailScreen extends StatelessWidget {
  final Warehouse warehouse;
  const WarehouseDetailScreen({super.key, required this.warehouse});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(warehouse.name)),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('ID: ${warehouse.id}'),
          const SizedBox(height: 8),
          Text('Sucursal: ${warehouse.branchId}'),
          const SizedBox(height: 8),
          Text('Activo: ${warehouse.isActive ? "Sí" : "No"}'),
          const SizedBox(height: 8),
          Text('Descripción: ${warehouse.description ?? ''}'),
        ]),
      ),
    );
  }
}
