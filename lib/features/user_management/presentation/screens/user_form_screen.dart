import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/user_bloc.dart';
import '../../domain/entities/user.dart';
import 'package:inventory/di.dart';
import 'package:inventory/core/data/local/app_database.dart' as local_db;

class UserFormScreen extends StatefulWidget {
  final User? user;
  const UserFormScreen({super.key, this.user});

  @override
  State<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends State<UserFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  List<local_db.Role> _roles = [];
  List<local_db.Branche> _branches = [];
  String? _selectedRoleId;
  String? _selectedBranchId;
  bool _saving = false;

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

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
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

  void _onSave() {
    if (!_formKey.currentState!.validate()) return;
    final bloc = context.read<UserBloc>();
    setState(() => _saving = true);

    if (widget.user == null) {
      // create
      final pwd = _password.text;
      final u = User(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        email: _email.text.trim(),
        name: _name.text.trim(),
        roleId: _selectedRoleId ?? '',
        branchId: _selectedBranchId ?? '',
      );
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
      bloc.add(UpdateUserEvent(u));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<UserBloc, UserState>(
      listener: (context, state) {
        if (state is UserOperationSuccess) {
          if (!mounted) return;
          setState(() => _saving = false);
          Navigator.of(context).pop(true);
        } else if (state is UserOperationFailure) {
          if (!mounted) return;
          setState(() => _saving = false);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${state.message}')));
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.user == null ? 'Nuevo usuario' : 'Editar usuario')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email)),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'El email es requerido';
                        if (!v.contains('@')) return 'Email inválido';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Nombre', prefixIcon: Icon(Icons.person))),
                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      value: _selectedRoleId,
                      decoration: const InputDecoration(labelText: 'Rol'),
                      items: _roles.map((r) => DropdownMenuItem(value: r.id, child: Text(r.name))).toList(),
                      onChanged: (v) => setState(() => _selectedRoleId = v),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _selectedBranchId,
                      decoration: const InputDecoration(labelText: 'Sucursal'),
                      items: _branches.map((b) => DropdownMenuItem(value: b.id, child: Text(b.name))).toList(),
                      onChanged: (v) => setState(() => _selectedBranchId = v),
                    ),
                    const SizedBox(height: 12),

                    if (widget.user == null) ...[
                      TextFormField(controller: _password, decoration: const InputDecoration(labelText: 'Contraseña'), obscureText: true, validator: (v) {
                        if (v == null || v.isEmpty) return 'Contraseña requerida';
                        if (v.length < 4) return 'Mínimo 4 caracteres';
                        return null;
                      }),
                      const SizedBox(height: 8),
                      TextFormField(controller: _confirm, decoration: const InputDecoration(labelText: 'Confirmar Contraseña'), obscureText: true, validator: (v) {
                        if (v == null || v.isEmpty) return 'Confirma la contraseña';
                        if (v != _password.text) return 'Las contraseñas no coinciden';
                        return null;
                      }),
                      const SizedBox(height: 12),
                    ],

                    ElevatedButton.icon(
                      onPressed: _saving ? null : _onSave,
                      icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save),
                      label: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12.0),
                        child: Text(_saving ? 'Guardando...' : 'Guardar'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
