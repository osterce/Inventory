import 'package:flutter/material.dart';
import '../../domain/entities/branch.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/branch_bloc.dart';
import '../bloc/branch_event.dart';
import '../bloc/branch_state.dart';

class BranchFormScreen extends StatefulWidget {
  final Branch? branch;
  const BranchFormScreen({super.key, this.branch});

  @override
  State<BranchFormScreen> createState() => _BranchFormScreenState();
}

class _BranchFormScreenState extends State<BranchFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _cityCtrl;
  bool _isActive = true;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.branch?.name ?? '');
    _addressCtrl = TextEditingController(text: widget.branch?.address ?? '');
    _cityCtrl = TextEditingController(text: widget.branch?.city ?? '');
    _isActive = widget.branch?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final branch = Branch(
      id: widget.branch?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: _nameCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      isActive: _isActive,
      createdAt: widget.branch?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    if (widget.branch == null) {
      context.read<BranchBloc>().add(CreateBranchEvent(branch));
    } else {
      context.read<BranchBloc>().add(UpdateBranchEvent(branch));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<BranchBloc, BranchState>(
      listener: (context, state) {
        if (state is BranchOperationSuccess) {
          // operation completed (create or update) -> pop with success
          if (Navigator.of(context).canPop()) Navigator.of(context).pop(true);
        } else if (state is BranchOperationFailure) {
          // show error
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${state.message}')));
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.branch == null ? 'Nueva sucursal' : 'Editar sucursal')),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(children: [
              TextFormField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Nombre'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null),
              TextFormField(controller: _addressCtrl, decoration: const InputDecoration(labelText: 'Dirección')),
              TextFormField(controller: _cityCtrl, decoration: const InputDecoration(labelText: 'Ciudad')),
              SwitchListTile(value: _isActive, onChanged: (v) => setState(() => _isActive = v), title: const Text('Activo')),
              const SizedBox(height: 16),
              BlocBuilder<BranchBloc, BranchState>(builder: (context, state) {
                final loading = state is BranchLoading;
                return ElevatedButton(onPressed: loading ? null : _save, child: loading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Guardar'));
              })
            ]),
          ),
        ),
      ),
    );
  }
}
