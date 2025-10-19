import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/user_bloc.dart';
import '../../domain/entities/user.dart';
import 'package:inventory/di.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;
import 'package:inventory/core/data/local/app_database.dart' as local_db;
// centralized logger
import 'package:inventory/core/utils/app_logger.dart';
// import 'package:flutter/foundation.dart'; // unused

class UserFormScreen extends StatefulWidget {
  final User? user;
  const UserFormScreen({super.key, this.user});

  @override
  State<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends State<UserFormScreen> {
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  List<local_db.Role> _roles = [];
  List<local_db.Branche> _branches = [];
  String? _selectedRoleId;
  String? _selectedBranchId;

  @override
  void initState() {
    super.initState();
    if (widget.user != null) {
      _email.text = widget.user!.email;
      _name.text = widget.user!.name ?? '';
      _selectedRoleId = widget.user!.roleId.isEmpty ? null : widget.user!.roleId;
      _selectedBranchId = widget.user!.branchId.isEmpty ? null : widget.user!.branchId;
    }
    _loadLookups();
  }

  Future<void> _loadLookups() async {
    try {
      final db = sl.get<local_db.AppDatabase>();
      final roles = await db.getAllRoles();
      final branches = await db.getAllBranches();
      if (!mounted) return;
      // Deduplicate by id to avoid duplicate Dropdown items
      final uniqueRoles = <String, local_db.Role>{};
      for (final r in roles) {
        uniqueRoles[r.id] = r;
      }
      final uniqueBranches = <String, local_db.Branche>{};
      for (final b in branches) {
        uniqueBranches[b.id] = b;
      }
      setState(() {
        _roles = uniqueRoles.values.toList();
        _branches = uniqueBranches.values.toList();
        // default selection if none provided or if previous selection isn't in the list
        if (_roles.isNotEmpty) {
          if (_selectedRoleId == null || !_roles.any((r) => r.id == _selectedRoleId)) {
            _selectedRoleId = _roles.first.id;
          }
        } else {
          _selectedRoleId = null;
        }
        if (_branches.isNotEmpty) {
          if (_selectedBranchId == null || !_branches.any((b) => b.id == _selectedBranchId)) {
            _selectedBranchId = _branches.first.id;
          }
        } else {
          _selectedBranchId = null;
        }
      });
    } catch (_) {
      // ignore lookup failures; form will still work with plain ids
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.user == null ? 'Nuevo usuario' : 'Editar usuario')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(children: [
          TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email')),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nombre')),
          const SizedBox(height: 12),
          // Role dropdown
          DropdownButtonFormField<String>(
            value: _selectedRoleId,
            decoration: const InputDecoration(labelText: 'Rol'),
            items: _roles.map((r) => DropdownMenuItem(value: r.id, child: Text(r.name))).toList(),
            onChanged: (v) {
              setState(() => _selectedRoleId = v);
            },
          ),
          const SizedBox(height: 12),
          // Branch dropdown
          DropdownButtonFormField<String>(
            value: _selectedBranchId,
            decoration: const InputDecoration(labelText: 'Sucursal'),
            items: _branches.map((b) => DropdownMenuItem(value: b.id, child: Text(b.name))).toList(),
            onChanged: (v) {
              setState(() => _selectedBranchId = v);
            },
          ),
          const SizedBox(height: 12),
          // Password fields (only used when creating a new user)
          if (widget.user == null) ...[
            TextField(controller: _password, decoration: const InputDecoration(labelText: 'Contraseña'), obscureText: true),
            const SizedBox(height: 8),
            TextField(controller: _confirm, decoration: const InputDecoration(labelText: 'Confirmar Contraseña'), obscureText: true),
            const SizedBox(height: 12),
          ],
          ElevatedButton(
            onPressed: () {
              // Emit create/update event and listen once for result to return success to caller
              final bloc = context.read<UserBloc>();
              final navigator = Navigator.of(context);
              late final StreamSubscription sub;
              sub = bloc.stream.listen((state) {
                if (!mounted) {
                  sub.cancel();
                  return;
                }
                if (state is UserOperationSuccess) {
                  sub.cancel();
                  navigator.pop(true);
                } else if (state is UserOperationFailure) {
                  sub.cancel();
                  navigator.pop(false);
                }
              });

              if (widget.user == null) {
                // Validate passwords
                final pwd = _password.text;
                final conf = _confirm.text;
                if (pwd.isEmpty || conf.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('La contraseña y su confirmación son requeridas')));
                  return;
                }
                if (pwd != conf) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Las contraseñas no coinciden')));
                  return;
                }

                final u = User(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  email: _email.text.trim(),
                  name: _name.text.trim(),
                  roleId: _selectedRoleId ?? '',
                  branchId: _selectedBranchId ?? '',
                );
                // Log payload and debug info
                AppLogger.d('UserFormScreen: creating user localId=${u.id} email=${u.email} role=${u.roleId} branch=${u.branchId}', name: 'UserFormScreen');
                AppLogger.d('UserFormScreen: password present=${pwd.isNotEmpty}', name: 'UserFormScreen');
                try {
                  final client = sl.get<supa.SupabaseClient>();
                  AppLogger.d('UserFormScreen: currentAuthUser=${client.auth.currentUser?.id} email=${client.auth.currentUser?.email}', name: 'UserFormScreen');
                } catch (e) {
                  AppLogger.d('UserFormScreen: failed to read Supabase client from DI: $e', name: 'UserFormScreen');
                }
                bloc.add(CreateUserEvent(u, password: pwd));
              } else {
                final old = widget.user!;
                final u = User(
                  id: old.id,
                  email: _email.text.trim(),
                  name: _name.text.trim(),
                  roleId: _selectedRoleId ?? old.roleId,
                  branchId: _selectedBranchId ?? old.branchId,
                );
                AppLogger.d('UserFormScreen: updating user id=${u.id} email=${u.email} role=${u.roleId} branch=${u.branchId}', name: 'UserFormScreen');
                bloc.add(UpdateUserEvent(u));
              }
              // If bloc never emits (shouldn't happen) the screen will remain until a result or back pressed.
            },
            child: const Text('Guardar'),
          )
        ]),
      ),
    );
  }
}
