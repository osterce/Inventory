import 'package:flutter/material.dart';
import '../../domain/entities/branch.dart';

class BranchDetailScreen extends StatelessWidget {
  final Branch branch;
  const BranchDetailScreen({super.key, required this.branch});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle sucursal')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Nombre: ${branch.name}'),
          Text('Dirección: ${branch.address}'),
          Text('Ciudad: ${branch.city}'),
          Text('Activo: ${branch.isActive ? 'Sí' : 'No'}'),
          Text('Creado: ${branch.createdAt ?? '-'}'),
          Text('Actualizado: ${branch.updatedAt ?? '-'}'),
        ]),
      ),
    );
  }
}
