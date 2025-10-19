class Role {
  final String id;
  final String name;
  final String? description;
  final String? permissions; // JSON string with permissions
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Role({required this.id, required this.name, this.description, this.permissions, this.createdAt, this.updatedAt});
}
