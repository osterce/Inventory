import 'dart:async';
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
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _permissions = TextEditingController();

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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.role == null ? 'Nuevo rol' : 'Editar rol')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(children: [
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nombre')),
          TextField(controller: _description, decoration: const InputDecoration(labelText: 'Descripción')),
          TextField(controller: _permissions, decoration: const InputDecoration(labelText: 'Permisos (JSON)')),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              final bloc = context.read<RoleBloc>();
              final navigator = Navigator.of(context);
              late final StreamSubscription sub;
              sub = bloc.stream.listen((state) {
                if (!mounted) {
                  sub.cancel();
                  return;
                }
                if (state is RoleOperationSuccess) {
                  sub.cancel();
                  navigator.pop(true);
                } else if (state is RoleOperationFailure) {
                  sub.cancel();
                  navigator.pop(false);
                }
              });

              if (widget.role == null) {
                final r = Role(id: DateTime.now().millisecondsSinceEpoch.toString(), name: _name.text.trim(), description: _description.text.trim().isEmpty ? null : _description.text.trim(), permissions: _permissions.text.trim().isEmpty ? null : _permissions.text.trim());
                debugPrint('RoleFormScreen: creating role ${r.id} name=${r.name}');
                bloc.add(CreateRoleEvent(r));
              } else {
                final old = widget.role!;
                final r = Role(id: old.id, name: _name.text.trim(), description: _description.text.trim().isEmpty ? null : _description.text.trim(), permissions: _permissions.text.trim().isEmpty ? null : _permissions.text.trim(), createdAt: old.createdAt, updatedAt: DateTime.now());
                bloc.add(UpdateRoleEvent(r));
              }
            },
            child: const Text('Guardar'),
          )
        ]),
      ),
    );
  }
}
