import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../presentation/bloc/product_bloc.dart';

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Use the ProductBloc from DI via the route that wraps this screen
      if (!mounted) return;
      try {
        final bloc = context.read<ProductBloc>();
        bloc.add(LoadProducts());
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Productos'),
        actions: [
          IconButton(onPressed: () => context.read<ProductBloc>().add(LoadProducts()), icon: const Icon(Icons.refresh)),
        ],
      ),
      body: BlocBuilder<ProductBloc, ProductState>(
        builder: (context, state) {
          if (state is ProductLoading) return const Center(child: CircularProgressIndicator());
          if (state is ProductOperationFailure) return Center(child: Text('Error: ${state.message}'));
          if (state is ProductLoaded) {
            final items = state.products;
            if (items.isEmpty) return const Center(child: Text('No hay productos'));
            return ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                final p = items[i];
                final id = (p is Map) ? (p['id'] ?? '') : (p?.id ?? '');
                final name = (p is Map) ? (p['name'] ?? '') : (p?.name ?? '');
                return ListTile(
                  title: Text(name.toString()),
                  subtitle: Text(id.toString()),
                      onTap: () async {
                        final bloc = context.read<ProductBloc>();
                        final res = await Navigator.of(context).pushNamed('/products/edit', arguments: items[i]);
                        if (!mounted) return;
                        if (res == true) {
                          bloc.add(LoadProducts());
                        }
                      },
                );
              },
            );
          }
          return const Center(child: Text('Sin datos'));
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final bloc = context.read<ProductBloc>();
          final res = await Navigator.of(context).pushNamed('/products/new');
          if (!mounted) return;
          if (res == true) {
            bloc.add(LoadProducts());
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
