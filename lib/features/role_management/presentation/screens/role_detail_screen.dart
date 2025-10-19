import 'package:flutter/material.dart';
import '../../domain/entities/role.dart';

class RoleDetailScreen extends StatelessWidget {
  final Role role;
  const RoleDetailScreen({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle rol')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Nombre: ${role.name}'),
          Text('Descripción: ${role.description ?? ''}'),
          Text('Permisos: ${role.permissions ?? ''}'),
        ]),
      ),
    );
  }
}
