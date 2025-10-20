import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../presentation/bloc/product_bloc.dart';

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final bloc = context.read<ProductBloc>();
        bloc.add(LoadProducts());
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

            final filtered = items.where((p) {
              final name = (p is Map) ? (p['name'] ?? '') : (p?.name ?? '');
              if (_searchQuery.isEmpty) return true;
              return name.toString().toLowerCase().contains(_searchQuery.toLowerCase());
            }).toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Buscar producto'),
                              onChanged: (v) => setState(() => _searchQuery = v),
                            ),
                          ),
                          const SizedBox(width: 12),
                          TextButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            child: const Text('Limpiar'),
                          )
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final p = filtered[i];
                      final id = (p is Map) ? (p['id'] ?? '') : (p?.id ?? '');
                      final name = (p is Map) ? (p['name'] ?? '') : (p?.name ?? '');
                      final sku = (p is Map) ? (p['sku'] ?? '') : (p?.sku ?? '');
                      final price = (p is Map) ? (p['price'] ?? '') : (p?.price ?? '');
                      final active = (p is Map) ? (p['isActive'] ?? true) : (p?.isActive ?? true);
                      final avatarLabel = (name.toString().isNotEmpty) ? name.toString()[0].toUpperCase() : '?';

                      return Card(
                        elevation: 1,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        child: ListTile(
                          leading: CircleAvatar(child: Text(avatarLabel)),
                          title: Text(name.toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Row(
                            children: [
                              if (sku.toString().isNotEmpty) Padding(padding: const EdgeInsets.only(right: 8.0), child: Chip(label: Text(sku.toString()))),
                              Text('Precio: ${price.toString()}', style: const TextStyle(fontSize: 13)),
                            ],
                          ),
                          trailing: IconButton(
                            icon: Icon(active == true ? Icons.check_circle : Icons.remove_circle, color: active == true ? Colors.green : Colors.grey),
                            onPressed: null,
                          ),
                          onTap: () async {
                            final bloc = context.read<ProductBloc>();
                            final res = await Navigator.of(context).pushNamed('/products/edit', arguments: p);
                            if (!mounted) return;
                            if (res == true) bloc.add(LoadProducts());
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          }
          return const Center(child: Text('Sin datos'));
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final bloc = context.read<ProductBloc>();
          final res = await Navigator.of(context).pushNamed('/products/new');
          if (!mounted) return;
          if (res == true) {
            bloc.add(LoadProducts());
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('Nuevo producto'),
      ),
    );
  }
}
