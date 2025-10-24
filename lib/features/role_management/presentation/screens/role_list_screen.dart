import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/role_bloc.dart';
import '../../domain/entities/role.dart' as domain;

class RoleListScreen extends StatefulWidget {
  const RoleListScreen({super.key});

  @override
  State<RoleListScreen> createState() => _RoleListScreenState();
}

class _RoleListScreenState extends State<RoleListScreen> {
  final TextEditingController _searchC = TextEditingController();
  String _searchTerm = '';
  @override
  void initState() {
    super.initState();
    // Load roles when screen is first shown
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RoleBloc>().add(LoadRoles());
    });
    _searchC.addListener(() {
      setState(() {
        _searchTerm = _searchC.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Roles'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _searchC,
              decoration: InputDecoration(
                hintText: 'Buscar rol...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchTerm.isNotEmpty ? IconButton(icon: const Icon(Icons.clear), onPressed: () => _searchC.clear()) : null,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.0)),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),
        ),
      ),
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
            final roles = state.roles;
            final filtered = _searchTerm.isEmpty ? roles : roles.where((r) {
              final name = r.name.toLowerCase();
              final desc = (r.description ?? '').toLowerCase();
              return name.contains(_searchTerm) || desc.contains(_searchTerm);
            }).toList();

            if (filtered.isEmpty) {
              return RefreshIndicator(
                onRefresh: () async => context.read<RoleBloc>().add(LoadRoles()),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(height: MediaQuery.of(context).size.height * 0.18),
                    const Icon(Icons.shield_outlined, size: 84, color: Colors.black26),
                    const SizedBox(height: 12),
                    const Center(child: Text('No hay roles', style: TextStyle(fontSize: 16))),
                    const SizedBox(height: 8),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 32.0),
                      child: Center(child: Text('Crea roles para controlar permisos de usuario.', textAlign: TextAlign.center)),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Nuevo rol'),
                        onPressed: () async {
                          final navigator = Navigator.of(context);
                          final bloc = context.read<RoleBloc>();
                          final res = await navigator.pushNamed('/roles/new');
                          if (res == true) bloc.add(LoadRoles());
                        },
                      ),
                    )
                  ],
                ),
              );
            }

            return RefreshIndicator(
              onRefresh: () async => context.read<RoleBloc>().add(LoadRoles()),
              child: ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final r = filtered[i];
                  final initials = r.name.isNotEmpty
                      ? r.name.trim().split(RegExp(r'\s+')).map((s) => s.isNotEmpty ? s[0] : '').take(2).join()
                      : '?';
                  return ListTile(
                    leading: CircleAvatar(child: Text(initials.toUpperCase())),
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
                      Switch.adaptive(
                        value: r.isActive,
                        activeColor: Colors.green,
                        inactiveThumbColor: Colors.grey,
                        onChanged: (val) {
                          // toggle role isActive and dispatch update
                          final updated = domain.Role(
                            id: r.id,
                            name: r.name,
                            description: r.description,
                            permissions: r.permissions,
                            isActive: val,
                            createdAt: r.createdAt,
                            updatedAt: r.updatedAt,
                          );
                          context.read<RoleBloc>().add(UpdateRoleEvent(updated));
                        },
                      ),
                    ]),
                  );
                },
              ),
            );
          }
          if (state is RoleOperationFailure) return Center(child: Text('Error: ${state.message}'));
          return const Center(child: Text('Sin roles'));
        }),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final navigator = Navigator.of(context);
          final bloc = context.read<RoleBloc>();
          final res = await navigator.pushNamed('/roles/new');
          if (res == true) bloc.add(LoadRoles());
        },
        icon: const Icon(Icons.add),
        label: const Text('Nuevo rol'),
      ),
    );
  }
}
