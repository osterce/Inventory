import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/login_bloc.dart';
import '../../domain/entities/login_result.dart';


class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final emailController = TextEditingController();
    final passwordController = TextEditingController();

    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(controller: emailController, decoration: const InputDecoration(labelText: 'Email')),
            TextField(controller: passwordController, decoration: const InputDecoration(labelText: 'Password'), obscureText: true),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                final bloc = BlocProvider.of<LoginBloc>(context);
                bloc.add(LoginSubmitted(emailController.text, passwordController.text));
              },
              child: const Text('Login'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                Navigator.of(context).pushNamed('/register');
              },
              child: const Text('Crear cuenta'),
            ),
            const SizedBox(height: 16),
            BlocListener<LoginBloc, LoginState>(
              listener: (context, state) {
                if (state is LoginSuccess) {
                  final modeText = state.mode == AuthMode.offline ? ' (offline)' : ' (online)';
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Login successful$modeText')));
                  Navigator.of(context).pushReplacementNamed('/home');
                }
                if (state is LoginFailure) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Login failed: ${state.message}')));
                }
              },
              child: BlocBuilder<LoginBloc, LoginState>(
                builder: (context, state) {
                  if (state is LoginLoading) return const CircularProgressIndicator();
                  return const SizedBox.shrink();
                },
              ),
            )
          ],
        ),
      ),
    );
  }
}
