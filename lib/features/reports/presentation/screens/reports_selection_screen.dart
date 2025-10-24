import 'package:flutter/material.dart';

class ReportsSelectionScreen extends StatelessWidget {
  const ReportsSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reportes')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.bar_chart),
                  title: const Text('Ventas y Compras por tienda y fechas'),
                  subtitle: const Text('Filtrar por sucursal y rango de fechas'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).pushNamed('/reports/sales_purchases'),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.swap_horiz),
                  title: const Text('Transferencias entre almacenes y tiendas'),
                  subtitle: const Text('Filtrar por origen, destino y rango de fechas'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).pushNamed('/reports/transfers'),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.today),
                  title: const Text('Reporte global de ventas del día'),
                  subtitle: const Text('Resumen de todas las ventas registradas hoy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).pushNamed('/reports/global_sales_today'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
