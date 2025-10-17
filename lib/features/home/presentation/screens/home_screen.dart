import 'package:flutter/material.dart';

// DI and services
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:inventory/features/login/presentation/bloc/auth_bloc.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              BlocProvider.of<AuthBloc>(context).add(LogoutRequested());
            },
          ),
        ],
      ),
      body: const Center(child: Text('Welcome to Inventory Home')),
    );
  }
}
