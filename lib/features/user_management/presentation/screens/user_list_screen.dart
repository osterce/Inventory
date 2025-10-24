import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/user_bloc.dart';
import '../../domain/entities/user.dart';

class UserListScreen extends StatefulWidget {
  const UserListScreen({super.key});

  @override
  State<UserListScreen> createState() => _UserListScreenState();
}

class _UserListScreenState extends State<UserListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  @override
  void initState() {
    super.initState();
    // Load users when screen is first shown (post-frame to avoid context issues)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<UserBloc>().add(LoadUsers());
    });
    _searchController.addListener(() => setState(() => _query = _searchController.text.trim()));
  }

  @override
  void dispose() {
    _searchController.removeListener(() {});
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openNewUser() async {
    final bloc = context.read<UserBloc>();
    final navigator = Navigator.of(context);
    final res = await navigator.pushNamed('/users/new');
    if (!mounted) return;
    // Refresh list after returning if form reported success
    if (res == true) bloc.add(LoadUsers());
  }

  Future<void> _refresh() async {
    context.read<UserBloc>().add(LoadUsers());
    // wait a short moment for UX; actual state updated by bloc
    await Future.delayed(const Duration(milliseconds: 300));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Usuarios')),
      body: BlocBuilder<UserBloc, UserState>(builder: (context, state) {
        if (state is UserLoading) return const Center(child: CircularProgressIndicator());
        if (state is UsersLoaded) {
          final all = List.of(state.users);
          // active first
          all.sort((a, b) => (b.active ? 1 : 0).compareTo(a.active ? 1 : 0));

          final filtered = _query.isEmpty
              ? all
              : all.where((u) {
                  final q = _query.toLowerCase();
                  final name = (u.name ?? '').toLowerCase();
                  final email = u.email.toLowerCase();
                  return name.contains(q) || email.contains(q);
                }).toList();

          return RefreshIndicator(
            onRefresh: _refresh,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Buscar por nombre o email',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(icon: const Icon(Icons.clear), onPressed: () => _searchController.clear())
                          : null,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                    ),
                  ),
                ),

                if (filtered.isEmpty)
                  Expanded(
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 48),
                          child: Column(
                            children: [
                              Icon(Icons.person_off, size: 64, color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              Text(_query.isEmpty ? 'No hay usuarios' : 'No se encontraron usuarios', style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
                              const SizedBox(height: 8),
                              Text(_query.isEmpty ? 'Agrega usuarios con el botón abajo.' : 'Intenta otra búsqueda.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                              const SizedBox(height: 20),
                              ElevatedButton.icon(onPressed: _openNewUser, icon: const Icon(Icons.add), label: const Text('Nuevo usuario')),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final u = filtered[idx];
            final initials = (u.name ?? u.email)
                            .split(RegExp(r'[\s._-]'))
                            .where((p) => p.isNotEmpty)
                            .map((p) => p[0].toUpperCase())
                            .take(2)
                            .join();

                        return ListTile(
                          leading: CircleAvatar(child: Text(initials.isEmpty ? '?' : initials)),
                          title: Text(u.name?.isNotEmpty == true ? u.name! : u.email),
                          subtitle: Text(u.email),
                          onTap: () => Navigator.of(context).pushNamed('/users/detail', arguments: u),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit),
                                tooltip: 'Editar',
                                onPressed: () async {
                                  final navigator = Navigator.of(context);
                                  final bloc = context.read<UserBloc>();
                                  final res = await navigator.pushNamed('/users/new', arguments: u);
                                  if (!mounted) return;
                                  if (res == true) bloc.add(LoadUsers());
                                },
                              ),
                              Switch.adaptive(
                                value: u.active,
                                activeColor: Colors.green,
                                inactiveThumbColor: Colors.grey,
                                onChanged: (val) {
                                  final toggled = User(id: u.id, email: u.email, name: u.name, active: val, roleId: u.roleId, branchId: u.branchId);
                                  context.read<UserBloc>().add(UpdateUserEvent(toggled));
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        }

        if (state is UserOperationFailure) return Center(child: Text('Error: ${state.message}'));
        return const Center(child: Text('Sin usuarios'));
      }),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewUser,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo usuario'),
      ),
    );
  }
}
