import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:inventory/di.dart';
import 'package:inventory/features/branch_management/domain/use_cases/get_branches.dart';
import 'package:inventory/features/branch_management/domain/entities/branch.dart' as branch_entity;
import 'package:inventory/features/warehouse_management/domain/use_cases/create_warehouse.dart';
import 'package:inventory/features/warehouse_management/domain/use_cases/update_warehouse.dart';
import '../../data/datasources/warehouse_branch_dao.dart';
import '../bloc/warehouse_bloc.dart';
import '../bloc/warehouse_event.dart';
import '../bloc/warehouse_state.dart';
import '../../domain/entities/warehouse.dart';

class WarehouseListScreen extends StatelessWidget {
  final String? branchId;
  const WarehouseListScreen({super.key, this.branchId});

  @override
  Widget build(BuildContext context) {
  final bloc = context.read<WarehouseBloc>();
  bloc.add(LoadWarehouses(branchId: branchId));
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
                      final confirmedFuture = showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Confirmar'),
                          content: const Text('¿Deseas eliminar este almacén?'),
                          actions: [
                            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
                            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Aceptar')),
                          ],
                        ),
                      );
                      confirmedFuture.then((confirmed) {
                        if (confirmed == true) {
                          bloc.add(DeleteWarehouseEvent(w.id));
                        }
                      });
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
  // Support multiple branch selection for the many-to-many mapping
  List<String> _selectedBranchIds = [];
  List<branch_entity.Branch> _branches = [];
  bool _loadingBranches = false;

  @override
  void initState() {
    super.initState();
    _nameC = TextEditingController(text: widget.warehouse?.name ?? '');
    _descC = TextEditingController(text: widget.warehouse?.description ?? '');
    _selectedBranchId = widget.warehouse?.branchId;
    if (widget.warehouse != null && widget.warehouse!.branchId.isNotEmpty) {
      _selectedBranchIds = [widget.warehouse!.branchId];
    }
    _loadBranches();
    // If editing an existing warehouse, load existing mappings so the
    // multi-select reflects all assigned branches.
    if (widget.warehouse != null) {
      _loadExistingMappings(widget.warehouse!.id);
    }
  }

  Future<void> _loadExistingMappings(String warehouseId) async {
    try {
      final rows = await sl.get<WarehouseBranchDao>().getBranchesForWarehouse(warehouseId);
      if (rows.isNotEmpty) {
        setState(() {
          _selectedBranchIds = rows.map((r) => r['branch_id']?.toString() ?? '').where((s) => s.isNotEmpty).toList();
          if (_selectedBranchIds.isNotEmpty) _selectedBranchId = _selectedBranchIds.first;
        });
      }
    } catch (_) {}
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
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Sucursales'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: _branches.map((b) {
                        final selected = _selectedBranchIds.contains(b.id);
                        return ChoiceChip(
                          label: Text(b.name),
                          selected: selected,
                          onSelected: (sel) {
                            setState(() {
                              if (sel) {
                                _selectedBranchIds.add(b.id);
                              } else {
                                _selectedBranchIds.remove(b.id);
                              }
                              // Keep the legacy single selectedBranchId for compatibility
                              _selectedBranchId = _selectedBranchIds.isNotEmpty ? _selectedBranchIds.first : null;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    if (_selectedBranchIds.isEmpty) const Text('Seleccione al menos una sucursal', style: TextStyle(color: Colors.red))
                  ]),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                if (!_formKey.currentState!.validate()) return;
                if (_selectedBranchIds.isEmpty) return; // require at least one
                final navigator = Navigator.of(context);
                final warehouseBloc = context.read<WarehouseBloc>();
                final id = widget.warehouse?.id ?? DateTime.now().millisecondsSinceEpoch.toString();
                final wh = Warehouse(id: id, name: _nameC.text, description: _descC.text, branchId: _selectedBranchId ?? (_selectedBranchIds.isNotEmpty ? _selectedBranchIds.first : ''));
                // Debug: selected branch ids are saved via DAO (removed temporary print)
                // Persist mappings locally first so repository.createWarehouse
                // can pick them up and send them to the remote API.
                try {
                  await sl.get<WarehouseBranchDao>().replaceMappingsForWarehouse(id, _selectedBranchIds);
                } catch (_) {}
                if (widget.warehouse == null) {
                  // Call the use case directly so we can await result. The
                  // Bloc will still observe DB changes.
                  try {
                    final res = await sl.get<CreateWarehouse>().call(wh);
                    res.fold((l) {}, (created) {});
                  } catch (_) {}
                } else {
                  try {
                    final res = await sl.get<UpdateWarehouse>().call(wh);
                    res.fold((l) {}, (u) {});
                  } catch (_) {}
                }
                // Ask the WarehouseBloc to reload so the previous list updates
                // immediately when we return.
                try {
                  warehouseBloc.add(LoadWarehouses());
                } catch (_) {}
                navigator.pop();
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
