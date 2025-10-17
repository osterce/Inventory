import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import '../../../../core/data/local/app_database.dart';
import 'package:drift/drift.dart' as d;
import '../../../../di.dart';
import '../../data/datasources/login_local_data_source.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _loading = false;

  Future<void> _register() async {
    setState(() => _loading = true);
    // Basic client-side validation
    if (_passwordCtrl.text != _confirmCtrl.text) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Las contraseñas no coinciden')));
      setState(() => _loading = false);
      return;
    }
    try {
      final res = await Supabase.instance.client.auth.signUp(
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
      );
      if (res.user != null) {
        // Persist credentials locally (email + password hash)
        try {
          final db = sl.get<AppDatabase>();
          final passwordHash = sha256.convert(utf8.encode(_passwordCtrl.text)).toString();
          final user = UsersCompanion(
            id: d.Value(res.user!.id),
            email: d.Value(_emailCtrl.text),
            passwordHash: d.Value(passwordHash),
          );
          await db.insertOrUpdateUser(user);

          // Cache token (uses secure storage or DB fallback)
          final local = sl.get<LoginLocalDataSource>();
          final accessToken = res.session?.accessToken;
          if (accessToken != null) await local.cacheToken(res.user!.id, accessToken);
        } catch (e) {
          // Non-fatal: show message but continue
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Advertencia: no se pudo guardar credenciales localmente: $e')));
        }

  if (!mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuario creado. Revisa tu correo para confirmar.')));
  Navigator.of(context).pop();
      } else {
  if (!mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Registro falló. Respuesta: ${res.session?.toJson() ?? 'no-session'}')));
      }
    } catch (e) {
  if (!mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Exception: $e')));
    } finally {
      setState(() => _loading = false);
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
            ElevatedButton(
              onPressed: _loading ? null : _register,
              child: _loading ? const CircularProgressIndicator() : const Text('Registrar'),
            )
          ],
        ),
      ),
    );
  }
}
