import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/user_bloc.dart';
import '../../domain/entities/user.dart';
import 'package:inventory/di.dart';
import 'package:inventory/core/data/local/app_database.dart' as local_db;
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

class UserFormScreen extends StatefulWidget {
  final User? user;
  const UserFormScreen({super.key, this.user});

  @override
  State<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends State<UserFormScreen> {
  final _email = TextEditingController();
  final _name = TextEditingController();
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
          const SizedBox(height: 16),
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
                final u = User(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  email: _email.text.trim(),
                  name: _name.text.trim(),
                  roleId: _selectedRoleId ?? '',
                  branchId: _selectedBranchId ?? '',
                );
                if (kDebugMode) {
                  developer.log('UserForm: creating user with values', name: 'user_form', error: null, stackTrace: null);
                  developer.log('email=${u.email}', name: 'user_form');
                  developer.log('name=${u.name}', name: 'user_form');
                  developer.log('roleId=${u.roleId}', name: 'user_form');
                  developer.log('branchId=${u.branchId}', name: 'user_form');
                }
                bloc.add(CreateUserEvent(u));
              } else {
                final old = widget.user!;
                final u = User(
                  id: old.id,
                  email: _email.text.trim(),
                  name: _name.text.trim(),
                  roleId: _selectedRoleId ?? old.roleId,
                  branchId: _selectedBranchId ?? old.branchId,
                );
                if (kDebugMode) {
                  developer.log('UserForm: updating user id=${old.id}', name: 'user_form');
                  developer.log('old: email=${old.email}, name=${old.name}, roleId=${old.roleId}, branchId=${old.branchId}', name: 'user_form');
                  developer.log('new: email=${u.email}, name=${u.name}, roleId=${u.roleId}, branchId=${u.branchId}', name: 'user_form');
                }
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
