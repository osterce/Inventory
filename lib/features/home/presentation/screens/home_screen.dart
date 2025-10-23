import 'package:flutter/material.dart';

// DI and services
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:async';
import 'package:inventory/features/login/presentation/bloc/auth_bloc.dart';
import '../../../../di.dart';
import '../../../../../core/data/sync/sync_service.dart';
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
                                const SizedBox(height: 4),
                                // Show user's branch (sucursal) if available
                                Text(
                                  info?['branch'] ?? info?['branch_name'] ?? 'Sin sucursal',
                                  style: TextStyle(color: Colors.white.withAlpha((0.8 * 255).toInt()), fontSize: 12),
                                ),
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
                          // Close drawer first so the modal appears above the rest of UI
                          try {
                            Navigator.of(context).pop();
                          } catch (_) {}

                          // Capture navigator and messenger before any await to avoid using BuildContext across async gaps
                          final rootNav = Navigator.of(context, rootNavigator: true);
                          final scaffold = ScaffoldMessenger.of(context);

                          // Run the async work in a microtask so the onTap callback itself is not async
                          Future.microtask(() {
                            // Show a modal progress indicator while fetching remote data (use root navigator)
                            // Capture dialogFuture synchronously before any await so we don't use BuildContext across async gaps.
                            Future<void>? dialogFuture;
                            try {
                              if (!rootNav.mounted) return;
                              dialogFuture = showDialog<void>(
                                context: rootNav.context,
                                barrierDismissible: false,
                                useRootNavigator: true,
                                builder: (ctx) => const Center(child: CircularProgressIndicator()),
                              );
                            } catch (_) {
                              dialogFuture = null;
                            }

                            // Start the sync future chain; do not await here so we keep this callback synchronous.
                            sl.get<SyncService>().syncRemoteToLocal().timeout(const Duration(seconds: 30)).then((_) {
                              // success - nothing special to do here
                            }).onError((error, stack) {
                              if (error is TimeoutException) {
                                final snack = SnackBar(content: Text('Timeout sincronizando: ${error.message ?? 'tiempo agotado'}'));
                                scaffold.showSnackBar(snack);
                              } else {
                                final snack = SnackBar(content: Text('Error al sincronizar datos: ${error.toString()}'));
                                scaffold.showSnackBar(snack);
                              }
                            }).whenComplete(() async {
                              // Ensure the progress dialog is closed in all cases. Use maybePop on the captured root navigator.
                              try {
                                if (dialogFuture != null) {
                                  await rootNav.maybePop();
                                }
                              } catch (_) {}

                              // Navigate to sales (even if sync failed) so user can continue working.
                              try {
                                await rootNav.pushNamed('/sales');
                              } catch (_) {}
                            });
                          });
                        },
                      ),
                    // The following entries are admin-only
                    if (isAdmin) ...[
                      ListTile(
                        leading: const Icon(Icons.shopping_bag),
                        title: const Text('Administrar productos'),
                        onTap: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).pushNamed('/products');
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.inventory_2),
                        title: const Text('Administrar inventarios'),
                        onTap: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).pushNamed('/inventory');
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
