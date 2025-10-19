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
  @override
  void initState() {
    super.initState();
    context.read<BranchBloc>().add(LoadBranches());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sucursales')),
      body: BlocBuilder<BranchBloc, BranchState>(
        builder: (context, state) {
          if (state is BranchLoading) return const Center(child: CircularProgressIndicator());
          if (state is BranchLoaded) {
            final List<Branch> items = state.branches;
            return ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, idx) {
                final b = items[idx];
                return ListTile(
                  title: Text(b.name),
                  subtitle: Text(b.address),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () async {
                        final bloc = context.read<BranchBloc>();
                        final res = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(builder: (_) => BlocProvider<BranchBloc>.value(
                            value: bloc,
                            child: BranchFormScreen(branch: b),
                          )),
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
            );
          }
          if (state is BranchOperationFailure) return Center(child: Text('Error: ${state.message}'));
          return const Center(child: Text('No hay sucursales'));
        },
      ),
      floatingActionButton: FloatingActionButton(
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
        child: const Icon(Icons.add),
      ),
    );
  }
}
