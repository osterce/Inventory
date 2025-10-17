import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../presentation/bloc/register_bloc.dart';
import '../../../../di.dart';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  Future<void> _register(BuildContext ctx) async {
    // Basic client-side validation
    if (_passwordCtrl.text != _confirmCtrl.text) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Las contraseñas no coinciden')));
      return;
    }
    if (kDebugMode) developer.log('Register button pressed: email=${_emailCtrl.text.trim()}', name: 'RegisterScreen');
    // dispatch bloc event via the provided context (must be under BlocProvider)
    try {
      ctx.read<RegisterBloc>().add(RegisterSubmitted(_emailCtrl.text.trim(), _passwordCtrl.text));
    } catch (e) {
      if (kDebugMode) developer.log('Register dispatch error: $e', name: 'RegisterScreen');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Crear cuenta')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
            TextField(controller: _passwordCtrl, decoration: const InputDecoration(labelText: 'Password'), obscureText: true),
            TextField(controller: _confirmCtrl, decoration: const InputDecoration(labelText: 'Confirmar Password'), obscureText: true),
            const SizedBox(height: 16),
            BlocProvider<RegisterBloc>(
              create: (_) => sl.get<RegisterBloc>(),
              child: BlocConsumer<RegisterBloc, RegisterState>(
                listener: (context, state) {
                  if (state is RegisterSuccess) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuario creado. Revisa tu correo para confirmar.')));
                    Navigator.of(context).pop();
                  } else if (state is RegisterFailure) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.message)));
                  }
                },
                builder: (context, state) {
                  final loading = state is RegisterLoading;
                  return ElevatedButton(
                    onPressed: loading ? null : () => _register(context),
                    child: loading ? const CircularProgressIndicator() : const Text('Registrar'),
                  );
                },
              ),
            )
          ],
        ),
      ),
    );
  }
}
