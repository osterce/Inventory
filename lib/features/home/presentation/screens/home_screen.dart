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
  const _AppDrawer();

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FutureBuilder<Map<String, String>?>(
              future: sl.get<LoginRepository>().getCurrentUserInfo(),
              builder: (context, snapshot) {
                final info = snapshot.data;
                final name = info?['name'];
                final email = info?['email'];
                final role = info?['role'];
                String initials = '';
                final initialsSource = (name != null && name.isNotEmpty) ? name : (email ?? '');
                if (initialsSource.isNotEmpty) {
                  final parts = initialsSource.split(RegExp(r'[\.\-_\s]'));
                  initials = parts.map((p) => p.isNotEmpty ? p[0].toUpperCase() : '').join();
                  if (initials.length > 2) initials = initials.substring(0, 2);
                }
                final roleLc = role?.toLowerCase() ?? '';
                final isAdmin = roleLc == 'administrador';
                final isVendor = roleLc == 'vendedor';

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DrawerHeader(
                      decoration: BoxDecoration(color: Theme.of(context).primaryColor),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          CircleAvatar(radius: 28, child: Text(initials.isEmpty ? '?' : initials, style: const TextStyle(fontSize: 20))),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name != null && name.isNotEmpty ? name : (email ?? 'Invitado'), style: const TextStyle(color: Colors.white, fontSize: 16)),
                                const SizedBox(height: 4),
                                Text(role != null && role.isNotEmpty ? role : 'Ver perfil', style: TextStyle(color: Colors.white.withAlpha((0.9 * 255).toInt()), fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Drawer entries filtered by role
                    ListTile(
                      leading: const Icon(Icons.home),
                      title: const Text('Inicio'),
                      onTap: () {
                        Navigator.of(context).pop();
                        Navigator.of(context).pushReplacementNamed('/home');
                      },
                    ),
                    // Ventas (visible to Vendedor and Administrador)
                    if (isVendor || isAdmin)
                      ListTile(
                        leading: const Icon(Icons.point_of_sale),
                        title: const Text('Ventas'),
                        onTap: () {
                          Navigator.of(context).pop();
                          // Placeholder: navigate to sales module when added
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Módulo Ventas aún no implementado')));
                        },
                      ),
                    // The following entries are admin-only
                    if (isAdmin) ...[
                      ListTile(
                        leading: const Icon(Icons.inventory_2),
                        title: const Text('Administrar inventarios'),
                        onTap: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).pushNamed('/inventory');
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.shopping_bag),
                        title: const Text('Administrar productos'),
                        onTap: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).pushNamed('/products');
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.people),
                        title: const Text('Administrar empleados'),
                        onTap: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).pushNamed('/employees');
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
                      ListTile(
                        leading: const Icon(Icons.warehouse),
                        title: const Text('Administrar almacenes'),
                        onTap: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).pushNamed('/warehouses');
                        },
                      ),
                    ],
                  ],
                );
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
