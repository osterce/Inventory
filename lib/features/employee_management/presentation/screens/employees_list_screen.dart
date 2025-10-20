import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../presentation/bloc/employees_bloc.dart';

class EmployeesListScreen extends StatefulWidget {
  const EmployeesListScreen({super.key});

  @override
  State<EmployeesListScreen> createState() => _EmployeesListScreenState();
}

class _EmployeesListScreenState extends State<EmployeesListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<EmployeesBloc>().add(LoadEmployees());
    });
  }

  Future<void> _refresh() async {
    context.read<EmployeesBloc>().add(LoadEmployees());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Empleados'),
        actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))],
      ),
      body: BlocBuilder<EmployeesBloc, EmployeesState>(
        builder: (context, state) {
          if (state is EmployeesLoading) return const Center(child: CircularProgressIndicator());
          if (state is EmployeesOperationFailure) return Center(child: Text('Error: ${state.message}'));
          if (state is EmployeesLoaded) {
            final items = state.employees;
            if (items.isEmpty) return const Center(child: Text('No hay empleados'));
            return ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final e = items[i];
                final id = (e is Map) ? (e['id'] ?? '') : (e?.id ?? '');
                final name = (e is Map) ? (e['name'] ?? '') : (e?.name ?? '');
                final email = (e is Map) ? (e['email'] ?? '') : (e?.email ?? '');
                return ListTile(
                  title: Text(name.toString()),
                  subtitle: Text(email.toString()),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () => context.read<EmployeesBloc>().add(DeleteEmployeeEvent(id.toString())),
                  ),
                );
              },
            );
          }
          return const Center(child: Text('Sin datos'));
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Crear empleado - pendiente')));
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
