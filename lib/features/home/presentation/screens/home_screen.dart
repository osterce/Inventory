import 'package:flutter/material.dart';

// DI and services
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:inventory/features/login/presentation/bloc/auth_bloc.dart';
import '../../../../di.dart';
import '../../../login/data/repository/login_repository.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      drawer: _AppDrawer(),
      body: const Center(child: Text('Welcome to Inventory Home')),
    );
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Theme.of(context).primaryColor),
              child: FutureBuilder<String?>(
                future: sl.get<LoginRepository>().getCurrentUserEmail(),
                builder: (context, snapshot) {
                  final email = snapshot.data;
                  String initials = '';
                  if (email != null && email.isNotEmpty) {
                    final parts = email.split('@').first.split(RegExp(r'[\.\-_]'));
                    initials = parts.map((p) => p.isNotEmpty ? p[0].toUpperCase() : '').join();
                    if (initials.length > 2) initials = initials.substring(0, 2);
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      CircleAvatar(radius: 28, child: Text(initials.isEmpty ? '?' : initials, style: const TextStyle(fontSize: 20))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(email ?? 'Invitado', style: const TextStyle(color: Colors.white, fontSize: 16)),
                            const SizedBox(height: 4),
                            Text('Ver perfil', style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home),
              title: const Text('Inicio'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).pushReplacementNamed('/home');
              },
            ),
            ListTile(
              leading: const Icon(Icons.inventory_2),
              title: const Text('Inventarios'),
              onTap: () {
                Navigator.of(context).pop();
                // Placeholder: navigate to inventories module when added
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Módulo Inventarios aún no implementado')));
              },
            ),
            ListTile(
              leading: const Icon(Icons.shopping_bag),
              title: const Text('Productos'),
              onTap: () {
                Navigator.of(context).pop();
                // Placeholder
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Módulo Productos aún no implementado')));
              },
            ),
            ListTile(
              leading: const Icon(Icons.manage_accounts),
              title: const Text('Administrar usuarios'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).pushNamed('/users');
              },
            ),
            ListTile(
              leading: const Icon(Icons.security),
              title: const Text('Administrar roles'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).pushNamed('/roles');
              },
            ),
            ListTile(
              leading: const Icon(Icons.location_city),
              title: const Text('Administrar sucursales'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).pushNamed('/branches');
              },
            ),
            const Spacer(),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Cerrar sesión'),
              onTap: () {
                Navigator.of(context).pop();
                BlocProvider.of<AuthBloc>(context).add(LogoutRequested());
              },
            ),
          ],
        ),
      ),
    );
  }
}
