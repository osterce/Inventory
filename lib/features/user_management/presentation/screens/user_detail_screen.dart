import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
// logging removed for production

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
  // list of branches prepared for fallback diagnostics (not logged in production)
      var matches = branches.where((b) => b.id.trim() == target).toList();
      var match = matches.isNotEmpty ? matches.first : null;
      // Fallback: maybe branch link is stored in userBranches table rather than in widget.user.branchId
      if (match == null) {
        // branch id not found directly. Checking userBranches...
        final userBranches = await _db.getAllUserBranches();
        local_db.UserBranche? ub;
        try {
          ub = userBranches.firstWhere((u) => u.userId.trim() == widget.user.id.trim());
        } catch (_) {
          ub = null;
        }
        if (ub != null) {
          final linkId = ub.branchId.trim();
          // found userBranches link for user
          matches = branches.where((b) => b.id.trim() == linkId).toList();
          match = matches.isNotEmpty ? matches.first : null;
        }
      }
      if (match == null) {
        // branch id not found locally. Available branches (id->name): ${trimmed}
      } else {
        // found branch ${match.id} -> ${match.name}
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
