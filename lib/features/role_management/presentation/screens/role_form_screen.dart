import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/role_bloc.dart';
import '../../domain/entities/role.dart';

class RoleFormScreen extends StatefulWidget {
  final Role? role;
  const RoleFormScreen({super.key, this.role});

  @override
  State<RoleFormScreen> createState() => _RoleFormScreenState();
}

class _RoleFormScreenState extends State<RoleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _permissions = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.role != null) {
      _name.text = widget.role!.name;
      _description.text = widget.role!.description ?? '';
      _permissions.text = widget.role!.permissions ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _permissions.dispose();
    super.dispose();
  }

  void _onSubmit() {
    if (!_formKey.currentState!.validate()) return;
    final bloc = context.read<RoleBloc>();
    setState(() => _saving = true);

    if (widget.role == null) {
      final r = Role(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: _name.text.trim(),
        description: _description.text.trim().isEmpty ? null : _description.text.trim(),
        permissions: _permissions.text.trim().isEmpty ? null : _permissions.text.trim(),
      );
      bloc.add(CreateRoleEvent(r));
    } else {
      final old = widget.role!;
      final r = Role(
        id: old.id,
        name: _name.text.trim(),
        description: _description.text.trim().isEmpty ? null : _description.text.trim(),
        permissions: _permissions.text.trim().isEmpty ? null : _permissions.text.trim(),
        createdAt: old.createdAt,
        updatedAt: DateTime.now(),
      );
      bloc.add(UpdateRoleEvent(r));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<RoleBloc, RoleState>(
      listener: (context, state) {
        if (state is RoleOperationSuccess) {
          if (!mounted) return;
          setState(() => _saving = false);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Guardado')));
          Navigator.of(context).pop(true);
        } else if (state is RoleOperationFailure) {
          if (!mounted) return;
          setState(() => _saving = false);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${state.message}')));
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.role == null ? 'Nuevo rol' : 'Editar rol')),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nombre'),
                validator: (v) => v == null || v.trim().isEmpty ? 'Nombre es requerido' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                decoration: const InputDecoration(labelText: 'Descripción'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _permissions,
                decoration: const InputDecoration(labelText: 'Permisos (JSON)'),
                maxLines: 4,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  try {
                    jsonDecode(v);
                    return null;
                  } catch (_) {
                    return 'JSON inválido';
                  }
                },
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _saving ? null : _onSubmit,
                child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Guardar'),
              )
            ]),
          ),
        ),
      ),
    );
  }
}
