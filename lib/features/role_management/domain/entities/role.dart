class Role {
  final String id;
  final String name;
  final String? description;
  final String? permissions; // JSON string with permissions
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Role({required this.id, required this.name, this.description, this.permissions, this.isActive = true, this.createdAt, this.updatedAt});
}
