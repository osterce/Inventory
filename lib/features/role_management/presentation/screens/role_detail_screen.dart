import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/role.dart';
import '../bloc/role_bloc.dart';

class RoleDetailScreen extends StatefulWidget {
  final Role role;
  const RoleDetailScreen({super.key, required this.role});

  @override
  State<RoleDetailScreen> createState() => _RoleDetailScreenState();
}

class _RoleDetailScreenState extends State<RoleDetailScreen> {
  String _prettyPermissions(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '—';
    try {
      final decoded = jsonDecode(raw);
      const encoder = JsonEncoder.withIndent('  ');
      return encoder.convert(decoded);
    } catch (_) {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final perms = _prettyPermissions(widget.role.permissions);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final bloc = context.read<RoleBloc>();

    return BlocListener<RoleBloc, RoleState>(
      listener: (context, state) {
        if (state is RoleOperationSuccess) {
          if (!mounted) return;
          if (navigator.canPop()) navigator.pop(true);
        } else if (state is RoleOperationFailure) {
          if (!mounted) return;
          messenger.showSnackBar(SnackBar(content: Text('Error: ${state.message}')));
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detalle rol'),
          actions: [
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: 'Editar',
              onPressed: () async {
                final res = await navigator.pushNamed('/roles/edit', arguments: widget.role);
                if (!mounted) return;
                if (res == true && navigator.canPop()) navigator.pop(true);
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete),
              tooltip: 'Eliminar',
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Confirmar'),
                    content: const Text('¿Deseas eliminar este rol? Esta acción no se puede deshacer.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
                      TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Eliminar')),
                    ],
                  ),
                );
                if (confirmed == true) {
                  bloc.add(DeleteRoleEvent(widget.role.id));
                }
              },
            )
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                radius: 28,
                child: Text(widget.role.name.isNotEmpty ? widget.role.name.trim().split(RegExp(r'\s+')).map((s) => s.isNotEmpty ? s[0] : '').take(2).join().toUpperCase() : '?'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.role.name, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    Chip(label: Text(widget.role.isActive ? 'Activo' : 'Inactivo'), backgroundColor: widget.role.isActive ? Colors.green.shade50 : Colors.red.shade50),
                    if (widget.role.createdAt != null) Chip(label: Text('Creado: ${widget.role.createdAt!.toLocal().toString().split('.').first}')),
                    if (widget.role.updatedAt != null) Chip(label: Text('Actualizado: ${widget.role.updatedAt!.toLocal().toString().split('.').first}')),
                  ])
                ]),
              )
            ]),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Descripción', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(widget.role.description ?? '—'),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('Permisos', style: TextStyle(fontWeight: FontWeight.bold)),
                    Row(children: [
                      IconButton(
                        icon: const Icon(Icons.copy, size: 20),
                        tooltip: 'Copiar permisos',
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: widget.role.permissions ?? ''));
                          if (!mounted) return;
                          messenger.showSnackBar(const SnackBar(content: Text('Permisos copiados')));
                        },
                      ),
                    ])
                  ]),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), color: Colors.grey.shade50),
                    padding: const EdgeInsets.all(8),
                    child: SelectableText(perms, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
                  )
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
