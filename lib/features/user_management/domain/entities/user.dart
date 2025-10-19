class User {
  final String id;
  final String email;
  final String? name;
  final bool active;
  final String roleId;
  final String branchId;

  User({required this.id, required this.email, this.name, this.active = true, required this.roleId, required this.branchId});
}
