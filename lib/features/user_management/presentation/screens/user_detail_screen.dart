import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

import '../../domain/entities/user.dart';
import '../../../../core/data/local/app_database.dart' as local_db;

class UserDetailScreen extends StatefulWidget {
  final User user;
  const UserDetailScreen({super.key, required this.user});

  @override
  State<UserDetailScreen> createState() => _UserDetailScreenState();
}

class _UserDetailScreenState extends State<UserDetailScreen> {
  String? _roleName;
  String? _branchName;
  bool _branchLoading = true;
  final local_db.AppDatabase _db = GetIt.instance.get<local_db.AppDatabase>();

  @override
  void initState() {
    super.initState();
    _loadRoleName();
    _loadBranchName();
  }

  Future<void> _loadRoleName() async {
    final roleId = widget.user.roleId;
    if (roleId.isEmpty) {
      setState(() => _roleName = null);
      return;
    }

    try {
      final roles = await _db.getAllRoles();
      final matches = roles.where((r) => r.id == roleId).toList();
      final local_db.Role? match = matches.isNotEmpty ? matches.first : null;
  setState(() => _roleName = match?.name);
    } catch (_) {
      // If anything fails, keep showing the raw id as fallback
      setState(() => _roleName = null);
    }
  }

  Future<void> _loadBranchName() async {
    final branchId = widget.user.branchId;
    if (branchId.isEmpty) {
      setState(() {
        _branchName = null;
        _branchLoading = false;
      });
      return;
    }

    try {
      final branches = await _db.getAllBranches();
      // Trim IDs to avoid mismatches caused by stray whitespace
      final target = branchId.trim();
      final trimmed = branches.map((b) => {'id': b.id.trim(), 'name': b.name}).toList();
      if (kDebugMode) developer.log('UserDetailScreen: looking for branch target="$target" among ${trimmed.map((m) => m['id']).toList()}', name: 'UserDetailScreen');
      var matches = branches.where((b) => b.id.trim() == target).toList();
      var match = matches.isNotEmpty ? matches.first : null;
      // Fallback: maybe branch link is stored in userBranches table rather than in widget.user.branchId
      if (match == null) {
        if (kDebugMode) developer.log('UserDetailScreen: branch id "$branchId" not found directly. Checking userBranches...', name: 'UserDetailScreen');
        final userBranches = await _db.getAllUserBranches();
        local_db.UserBranche? ub;
        try {
          ub = userBranches.firstWhere((u) => u.userId.trim() == widget.user.id.trim());
        } catch (_) {
          ub = null;
        }
        if (ub != null) {
          final linkId = ub.branchId.trim();
          if (kDebugMode) developer.log('UserDetailScreen: found userBranches link for user ${widget.user.id} -> $linkId', name: 'UserDetailScreen');
          matches = branches.where((b) => b.id.trim() == linkId).toList();
          match = matches.isNotEmpty ? matches.first : null;
        }
      }
      if (match == null) {
        if (kDebugMode) {
          developer.log('UserDetailScreen: branch id "$branchId" not found locally. Available branches (id->name): ${trimmed}', name: 'UserDetailScreen');
        }
      } else {
        if (kDebugMode) developer.log('UserDetailScreen: found branch ${match.id} -> ${match.name}', name: 'UserDetailScreen');
      }
      setState(() {
        _branchName = match?.name;
        _branchLoading = false;
      });
    } catch (_) {
      setState(() {
        _branchName = null;
        _branchLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle usuario')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Usuario: ${user.active ? 'Activo' : 'Deshabilitado'}'),
          Text('Nombre: ${user.name ?? ''}'),
          Text('Email: ${user.email}'),
          Text('Rol: ${_roleName ?? user.roleId}'),
          if (_branchLoading)
            const Text('Sucursal: Cargando...')
          else
            Text('Sucursal: ${_branchName ?? (user.branchId.isEmpty ? '-' : user.branchId)}'),
        ]),
      ),
    );
  }
}
