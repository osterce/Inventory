import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// DI and services
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:async';
import 'package:inventory/features/login/presentation/bloc/auth_bloc.dart';
import '../../../../di.dart';
import '../../../../../core/data/sync/sync_service.dart';
import '../../../login/data/repository/login_repository.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _syncing = false;
  String? _role;
  String? _name;
  String? _branch;
  bool? _isAdmin;
  bool? _isVendor;
  DateTime? _lastSync;
  StreamSubscription<DateTime?>? _lastSyncSub;

  Future<void> _onSyncPressed() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    final scaffold = ScaffoldMessenger.of(context);
    try {
      await sl.get<SyncService>().syncRemoteToLocal().timeout(const Duration(seconds: 30));
      if (!mounted) return;
      scaffold.showSnackBar(const SnackBar(content: Text('Sincronización completada')));
    } on TimeoutException catch (e) {
      if (!mounted) return;
      scaffold.showSnackBar(SnackBar(content: Text('Timeout sincronizando: ${e.message ?? 'tiempo agotado'}')));
    } catch (e) {
      if (!mounted) return;
      scaffold.showSnackBar(SnackBar(content: Text('Error sincronizando: ${e.toString()}')));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadUserRole();
    // Subscribe to SyncService last-sync updates so the UI shows the real
    // last operation time instead of DateTime.now(). This will update when
    // syncLocalToRemote or syncRemoteToLocal sets the timestamp.
    try {
      final svc = sl.get<SyncService>();
      _lastSync = svc.lastSyncUtc?.toLocal();
      _lastSyncSub = svc.lastSyncStream.listen((dt) {
        if (!mounted) return;
        setState(() => _lastSync = dt?.toLocal());
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _lastSyncSub?.cancel();
    super.dispose();
  }

  Future<void> _loadUserRole() async {
    try {
      final info = await sl.get<LoginRepository>().getCurrentUserInfo();
      if (!mounted) return;
      final role = info?['role'] ?? '';
      final roleLc = role.toLowerCase();
      final name = info?['name'] ?? info?['username'] ?? '';
      final branch = info?['branch'] ?? info?['branch_name'] ?? '';
      setState(() {
        _role = role;
        _name = name.isNotEmpty ? name : null;
        _branch = branch.isNotEmpty ? branch : null;
        _isAdmin = roleLc == 'administrador';
        _isVendor = roleLc == 'vendedor';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _role = null;
        _name = null;
        _branch = null;
        _isAdmin = false;
        _isVendor = false;
      });
    }
  }

  Widget _buildQuickTile(String label, IconData icon, String route) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          try {
            Navigator.of(context).pushNamed(route);
          } catch (_) {}
        },
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 28, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 8),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTiles() {
    final tiles = <Widget>[];

    // Sales visible to vendors and admins
    if ((_isAdmin ?? false) || (_isVendor ?? false)) {
      tiles.add(_buildQuickTile('Ventas', Icons.point_of_sale, '/sales'));
    }

    // Admin-only tiles
    if (_isAdmin ?? false) {
      tiles.addAll([
        _buildQuickTile('Productos', Icons.shopping_bag, '/products'),
        _buildQuickTile('Inventario', Icons.inventory_2, '/inventory'),
        _buildQuickTile('Sucursales', Icons.location_city, '/branches'),
        _buildQuickTile('Almacenes', Icons.warehouse, '/warehouses'),
        _buildQuickTile('Usuarios', Icons.manage_accounts, '/users'),
        _buildQuickTile('Roles', Icons.security, '/roles'),
        _buildQuickTile('Reportes', Icons.insert_chart_outlined, '/reports'),
      ]);
    }

    if (tiles.isEmpty) {
      // If the user has no special permissions, show a helpful tile
      tiles.add(
        Card(
          elevation: 1,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text('No tienes accesos rápidos. Contacta con administrador.', textAlign: TextAlign.center),
            ),
          ),
        ),
      );
    }

    return tiles;
  }

  @override
  Widget build(BuildContext context) {
  final dateStr = _lastSync != null ? DateFormat('dd/MM/yy HH:mm').format(_lastSync!) : 'Nunca sincronizado';
    final roleText = _role ?? '—';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inicio'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: _syncing
                ? const Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
                : IconButton(onPressed: _onSyncPressed, icon: const Icon(Icons.sync)),
          ),
        ],
      ),
      drawer: const _AppDrawer(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      CircleAvatar(radius: 28, backgroundColor: Theme.of(context).colorScheme.primary.withAlpha(26), child: Icon(Icons.storefront_outlined, color: Theme.of(context).colorScheme.primary)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Bienvenido!!', style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: 6),
                            if (_name != null) Text('$_name ', style: Theme.of(context).textTheme.bodyLarge),
                            const SizedBox(height: 6),
                            if (_branch != null) Text('$_branch ', style: Theme.of(context).textTheme.bodySmall),
                            const SizedBox(height: 6),
                            Text('$roleText ', style: Theme.of(context).textTheme.bodySmall),
                            const SizedBox(height: 6),
                            Text('Última sincronización: $dateStr', style: Theme.of(context).textTheme.bodySmall),
                            const SizedBox(height: 8),
                            Text('Accede rápidamente a las funciones principales', style: Theme.of(context).textTheme.bodySmall),
                            // Nombre de usuario y sucursal solicitados
                          ],
                        ),
                      ),
                      // Sync button removed from welcome card (sync is available in AppBar)
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              Expanded(
                child: _isAdmin == null || _isVendor == null
                    ? const Center(child: CircularProgressIndicator())
                    : GridView.count(
                        crossAxisCount: MediaQuery.of(context).size.width > 600 ? 4 : 3,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        children: _buildTiles(),
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          try {
            Navigator.of(context).pushNamed('/sales/new');
          } catch (_) {}
        },
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('Nueva venta'),
      ),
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
                      ListTile(
                        leading: const Icon(Icons.insert_chart_outlined),
                        title: const Text('Reportes'),
                        onTap: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).pushNamed('/reports');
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
