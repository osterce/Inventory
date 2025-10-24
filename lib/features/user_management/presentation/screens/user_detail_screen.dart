import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../bloc/user_bloc.dart';
import '../../domain/entities/user.dart';
import '../../../../core/data/local/app_database.dart' as local_db;

class UserDetailScreen extends StatefulWidget {
	final User user;
	const UserDetailScreen({super.key, required this.user});

	@override
	State<UserDetailScreen> createState() => _UserDetailScreenState();
}

class _UserDetailScreenState extends State<UserDetailScreen> {
	late User _user;
	String? _roleName;
	String? _branchName;
	bool _branchLoading = true;
	final local_db.AppDatabase _db = GetIt.instance.get<local_db.AppDatabase>();

	@override
	void initState() {
		super.initState();
		_user = widget.user;
		_loadRoleName();
		_loadBranchName();
	}

	Future<void> _loadRoleName() async {
		final roleId = _user.roleId;
		if (roleId.isEmpty) {
			setState(() => _roleName = null);
			return;
		}

		try {
				final roles = await _db.getAllRoles();
				local_db.Role? match;
				for (final r in roles) {
					if (r.id == roleId) {
						match = r;
						break;
					}
				}
				setState(() => _roleName = match?.name);
		} catch (_) {
			setState(() => _roleName = null);
		}
	}

	Future<void> _loadBranchName() async {
		final branchId = _user.branchId;
		if (branchId.isEmpty) {
			setState(() {
				_branchName = null;
				_branchLoading = false;
			});
			return;
		}

		try {
			final branches = await _db.getAllBranches();
			final target = branchId.trim();
				local_db.Branche? match;
				for (final b in branches) {
					if (b.id.trim() == target) {
						match = b;
						break;
					}
				}

				if (match == null) {
					final userBranches = await _db.getAllUserBranches();
					local_db.UserBranche? ub;
					for (final u in userBranches) {
						if (u.userId.trim() == _user.id.trim()) {
							ub = u;
							break;
						}
					}
					if (ub != null) {
						for (final b in branches) {
							if (b.id.trim() == ub.branchId.trim()) {
								match = b;
								break;
							}
						}
					}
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

	Future<void> _onEdit() async {
			final navigator = Navigator.of(context);
			final bloc = context.read<UserBloc>();
			final messenger = ScaffoldMessenger.of(context);
			final res = await navigator.pushNamed('/users/new', arguments: _user);
			if (!mounted) return;
			if (res == true) {
				// Refresh list and reload details
				bloc.add(LoadUsers());
				_loadRoleName();
				_loadBranchName();
				messenger.showSnackBar(const SnackBar(content: Text('Usuario actualizado')));
			}
	}

	Future<void> _toggleActive() async {
			final bloc = context.read<UserBloc>();
			final messenger = ScaffoldMessenger.of(context);
			final confirm = await showDialog<bool>(
				context: context,
				builder: (ctx) => AlertDialog(
					title: Text(_user.active ? 'Desactivar usuario' : 'Activar usuario'),
					content: Text(_user.active ? '¿Seguro deseas desactivar este usuario?' : '¿Deseas activar este usuario?'),
					actions: [
						TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
						ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Confirmar')),
					],
				),
			);

			if (confirm != true) return;

			final toggled = User(id: _user.id, email: _user.email, name: _user.name, active: !_user.active, roleId: _user.roleId, branchId: _user.branchId);
			bloc.add(UpdateUserEvent(toggled));
			setState(() => _user = toggled);
			messenger.showSnackBar(SnackBar(content: Text(_user.active ? 'Usuario activado' : 'Usuario desactivado')));
	}

	@override
	Widget build(BuildContext context) {
		final user = _user;
		final initials = (user.name ?? user.email)
				.split(RegExp(r'[\s._-]'))
				.where((p) => p.isNotEmpty)
				.map((p) => p[0].toUpperCase())
				.take(2)
				.join();

		return Scaffold(
			appBar: AppBar(title: const Text('Detalle usuario')),
			body: SingleChildScrollView(
				padding: const EdgeInsets.all(16.0),
				child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
					Card(
						elevation: 2,
						shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
						child: Padding(
							padding: const EdgeInsets.all(16.0),
							child: Row(children: [
								CircleAvatar(radius: 30, child: Text(initials.isEmpty ? '?' : initials, style: const TextStyle(fontSize: 20))),
								const SizedBox(width: 12),
								Expanded(
									child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
										Text(user.name?.isNotEmpty == true ? user.name! : user.email, style: Theme.of(context).textTheme.titleMedium),
										const SizedBox(height: 6),
										Text(user.email, style: Theme.of(context).textTheme.bodySmall),
										const SizedBox(height: 8),
										Row(children: [
											Chip(label: Text(user.active ? 'Activo' : 'Deshabilitado'), backgroundColor: user.active ? Colors.green.shade50 : Colors.grey.shade200),
											const SizedBox(width: 8),
											if (_roleName != null) Chip(label: Text(_roleName!))
											else Chip(label: Text(user.roleId)),
										])
									]),
								)
							]),
						),
					),

					const SizedBox(height: 16),

					Card(
						child: Column(children: [
							ListTile(title: const Text('Nombre'), subtitle: Text(user.name ?? '-')),
							const Divider(height: 1),
							ListTile(title: const Text('Email'), subtitle: Text(user.email)),
							const Divider(height: 1),
							ListTile(title: const Text('Rol'), subtitle: Text(_roleName ?? user.roleId)),
							const Divider(height: 1),
							ListTile(
								title: const Text('Sucursal'),
								subtitle: _branchLoading ? const Text('Cargando...') : Text(_branchName ?? (user.branchId.isEmpty ? '-' : user.branchId)),
							),
						]),
					),

					const SizedBox(height: 20),

					Row(children: [
						Expanded(child: OutlinedButton.icon(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back), label: const Text('Volver'))),
						const SizedBox(width: 12),
						Expanded(child: ElevatedButton.icon(onPressed: _onEdit, icon: const Icon(Icons.edit), label: const Text('Editar'))),
					]),

					const SizedBox(height: 12),
					ElevatedButton.icon(
						onPressed: _toggleActive,
						icon: Icon(user.active ? Icons.lock_open : Icons.lock),
						label: Text(user.active ? 'Desactivar usuario' : 'Activar usuario'),
						style: ElevatedButton.styleFrom(backgroundColor: user.active ? Colors.orange : Colors.green),
					),
				]),
			),
		);
	}
}

