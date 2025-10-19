import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/utils/app_logger.dart';
import '../bloc/user_bloc.dart';
import '../../domain/entities/user.dart';

class UserListScreen extends StatefulWidget {
  const UserListScreen({super.key});

  @override
  State<UserListScreen> createState() => _UserListScreenState();
}

class _UserListScreenState extends State<UserListScreen> {
  @override
  void initState() {
    super.initState();
    // Load users when screen is first shown (post-frame to avoid context issues)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppLogger.d('UserListScreen: requesting LoadUsers', name: 'UserListScreen');
      context.read<UserBloc>().add(LoadUsers());
    });
  }

  Future<void> _openNewUser() async {
    final bloc = context.read<UserBloc>();
    final navigator = Navigator.of(context);
    final res = await navigator.pushNamed('/users/new');
    if (!mounted) return;
    // Refresh list after returning if form reported success
    if (res == true) bloc.add(LoadUsers());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Usuarios')),
      body: BlocBuilder<UserBloc, UserState>(builder: (context, state) {
        if (state is UserLoading) return const Center(child: CircularProgressIndicator());
        if (state is UsersLoaded) {
          final users = List.of(state.users);
          {
            final ids = users.map((u) => u.id).toList();
            AppLogger.d('UserListScreen: UsersLoaded count=${users.length} ids=$ids', name: 'UserListScreen');
          }
          users.sort((a, b) => (b.active ? 1 : 0).compareTo(a.active ? 1 : 0)); // active first
          return ListView.builder(
            itemCount: users.length,
            itemBuilder: (context, idx) {
              final u = users[idx];
              return ListTile(
                title: Text(u.email),
                subtitle: Text(u.name ?? ''),
                onTap: () {
                  Navigator.of(context).pushNamed('/users/detail', arguments: u);
                },
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.visibility),
                      tooltip: 'Detalle',
                      onPressed: () => Navigator.of(context).pushNamed('/users/detail', arguments: u),
                    ),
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
                    // Replace toggle icon with a switch for clearer UX
                    Switch.adaptive(
                      value: u.active,
                      activeColor: Colors.green,
                      inactiveThumbColor: Colors.grey,
                      onChanged: (val) {
                        final toggled = User(id: u.id, email: u.email, name: u.name, active: val, roleId: u.roleId, branchId: u.branchId);
                        AppLogger.d('[user_list] toggling user ${u.id} active ${u.active} -> $val', name: 'UserListScreen');
                        context.read<UserBloc>().add(UpdateUserEvent(toggled));
                      },
                    ),
                  ],
                ),
              );
            },
          );
        }
        if (state is UserOperationFailure) return Center(child: Text('Error: ${state.message}'));
        return const Center(child: Text('Sin usuarios'));
      }),
      floatingActionButton: FloatingActionButton(
        onPressed: _openNewUser,
        child: const Icon(Icons.add),
      ),
    );
  }
}
