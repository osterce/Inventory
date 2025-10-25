import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../presentation/bloc/register_bloc.dart';
import '../../../../di.dart';
// logging removed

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
    debugPrint('Register: button pressed for email=${_emailCtrl.text.trim()}');
    if (_passwordCtrl.text != _confirmCtrl.text) {
      debugPrint('Register: password mismatch');
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Las contraseñas no coinciden')));
      return;
    }

    // register button pressed -> dispatch bloc event via the provided context (must be under BlocProvider)
    try {
      debugPrint('Register: dispatching RegisterSubmitted for ${_emailCtrl.text.trim()}');
      ctx.read<RegisterBloc>().add(RegisterSubmitted(_emailCtrl.text.trim(), _passwordCtrl.text));
      debugPrint('Register: event dispatched');
    } catch (e, st) {
      debugPrint('Register: failed to dispatch RegisterSubmitted - $e\n$st');
      // Optionally show UI feedback
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error al intentar registrar')));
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
                  debugPrint('RegisterBloc: new state -> ${state.runtimeType}');
                  if (state is RegisterSuccess) {
                    debugPrint('RegisterBloc: success for email=${_emailCtrl.text.trim()}');
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuario creado. Revisa tu correo para confirmar.')));
                    Navigator.of(context).pop();
                  } else if (state is RegisterFailure) {
                    debugPrint('RegisterBloc: failure -> ${state.message}');
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.message)));
                  } else if (state is RegisterLoading) {
                    debugPrint('RegisterBloc: loading...');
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
