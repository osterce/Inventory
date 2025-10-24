import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/branch.dart';
import '../bloc/branch_bloc.dart';
import '../bloc/branch_event.dart';
import '../bloc/branch_state.dart';
import 'branch_form_screen.dart';
import 'branch_detail_screen.dart';

class BranchListScreen extends StatefulWidget {
  const BranchListScreen({super.key});

  @override
  State<BranchListScreen> createState() => _BranchListScreenState();
}

class _BranchListScreenState extends State<BranchListScreen> {
  final TextEditingController _searchC = TextEditingController();
  String _searchTerm = '';
  @override
  void initState() {
    super.initState();
    context.read<BranchBloc>().add(LoadBranches());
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
        title: const Text('Sucursales'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _searchC,
              decoration: InputDecoration(
                hintText: 'Buscar sucursal...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchTerm.isNotEmpty
                    ? IconButton(icon: const Icon(Icons.clear), onPressed: () => _searchC.clear())
                    : null,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.0)),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),
        ),
      ),
      body: BlocBuilder<BranchBloc, BranchState>(
        builder: (context, state) {
          if (state is BranchLoading) return const Center(child: CircularProgressIndicator());
          if (state is BranchLoaded) {
            final List<Branch> items = state.branches;
            final filtered = _searchTerm.isEmpty
                ? items
                : items.where((b) {
                    final name = b.name.toLowerCase();
                    final addr = b.address.toLowerCase();
                    return name.contains(_searchTerm) || addr.contains(_searchTerm);
                  }).toList();

            if (filtered.isEmpty) {
              return RefreshIndicator(
                onRefresh: () async => context.read<BranchBloc>().add(LoadBranches()),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(height: MediaQuery.of(context).size.height * 0.18),
                    const Icon(Icons.store, size: 84, color: Colors.black26),
                    const SizedBox(height: 12),
                    const Center(child: Text('No hay sucursales', style: TextStyle(fontSize: 16))),
                    const SizedBox(height: 8),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 32.0),
                      child: Center(child: Text('Crea una nueva sucursal para comenzar a gestionar tus almacenes y ventas.', textAlign: TextAlign.center)),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Nueva sucursal'),
                        onPressed: () async {
                          final bloc = context.read<BranchBloc>();
                          final res = await Navigator.of(context).push<bool>(
                            MaterialPageRoute(builder: (_) => BlocProvider<BranchBloc>.value(value: bloc, child: const BranchFormScreen())),
                          );
                          if (res == true) bloc.add(LoadBranches());
                        },
                      ),
                    )
                  ],
                ),
              );
            }

            return RefreshIndicator(
              onRefresh: () async => context.read<BranchBloc>().add(LoadBranches()),
              child: ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, idx) {
                  final b = filtered[idx];
          final initials = b.name.isNotEmpty
            ? b.name.trim().split(RegExp(r'\s+')).map((s) => s.isNotEmpty ? s[0] : '').take(2).join()
            : '?';
                  return ListTile(
                    leading: CircleAvatar(child: Text(initials.toUpperCase())),
                    title: Text(b.name),
                    subtitle: Text(b.address),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        icon: const Icon(Icons.edit),
                        onPressed: () async {
                          final bloc = context.read<BranchBloc>();
                          final res = await Navigator.of(context).push<bool>(
                            MaterialPageRoute(builder: (_) => BlocProvider<BranchBloc>.value(value: bloc, child: BranchFormScreen(branch: b))),
                          );
                          if (res == true) bloc.add(LoadBranches());
                        },
                      ),
                      IconButton(
                        icon: Icon(b.isActive ? Icons.check_circle : Icons.cancel, color: b.isActive ? Colors.green : Colors.red),
                        onPressed: () {},
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () {
                          showDialog(context: context, builder: (ctx) => AlertDialog(
                            title: const Text('Confirmar'),
                            content: const Text('Eliminar sucursal?'),
                            actions: [
                              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
                              TextButton(onPressed: () {
                                Navigator.of(ctx).pop();
                                context.read<BranchBloc>().add(DeleteBranchEvent(b.id));
                              }, child: const Text('Borrar'))
                            ],
                          ));
                        },
                      ),
                    ]),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BranchDetailScreen(branch: b))),
                  );
                },
              ),
            );
          }
          if (state is BranchOperationFailure) return Center(child: Text('Error: ${state.message}'));
          return const Center(child: Text('No hay sucursales'));
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final bloc = context.read<BranchBloc>();
          final res = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => BlocProvider<BranchBloc>.value(
              value: bloc,
              child: const BranchFormScreen(),
            )),
          );
          if (res == true) bloc.add(LoadBranches());
        },
        icon: const Icon(Icons.add),
        label: const Text('Nueva sucursal'),
      ),
    );
  }
}
