import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/role_bloc.dart';

class RoleListScreen extends StatefulWidget {
  const RoleListScreen({super.key});

  @override
  State<RoleListScreen> createState() => _RoleListScreenState();
}

class _RoleListScreenState extends State<RoleListScreen> {
  @override
  void initState() {
    super.initState();
    // Load roles when screen is first shown
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RoleBloc>().add(LoadRoles());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Roles')),
      body: BlocListener<RoleBloc, RoleState>(
        listener: (context, state) {
          if (state is RoleOperationSuccess) {
            // Refresh list after successful create/update/delete
            context.read<RoleBloc>().add(LoadRoles());
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Operación completada')));
          } else if (state is RoleOperationFailure) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${state.message}')));
          }
        },
        child: BlocBuilder<RoleBloc, RoleState>(builder: (context, state) {
          if (state is RoleLoading) return const Center(child: CircularProgressIndicator());
          if (state is RolesLoaded) {
            return ListView.builder(
              itemCount: state.roles.length,
              itemBuilder: (context, i) {
                final r = state.roles[i];
                return ListTile(
                  title: Text(r.name),
                  subtitle: Text(r.description ?? ''),
                  onTap: () async {
                    final navigator = Navigator.of(context);
                    final bloc = context.read<RoleBloc>();
                    final res = await navigator.pushNamed('/roles/detail', arguments: r);
                    if (res == true) bloc.add(LoadRoles());
                  },
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () async {
                        final navigator = Navigator.of(context);
                        final bloc = context.read<RoleBloc>();
                        final res = await navigator.pushNamed('/roles/edit', arguments: r);
                        if (res == true) bloc.add(LoadRoles());
                      },
                    ),
                    IconButton(icon: const Icon(Icons.delete), onPressed: () => context.read<RoleBloc>().add(DeleteRoleEvent(r.id))),
                  ]),
                );
              },
            );
          }
          if (state is RoleOperationFailure) return Center(child: Text('Error: ${state.message}'));
          return const Center(child: Text('Sin roles'));
        }),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final navigator = Navigator.of(context);
          final bloc = context.read<RoleBloc>();
          final res = await navigator.pushNamed('/roles/new');
          if (res == true) bloc.add(LoadRoles());
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
