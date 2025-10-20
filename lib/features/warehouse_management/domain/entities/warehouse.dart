class Warehouse {
  final String id;
  final String name;
  final String? description;
  final String branchId;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Warehouse({
    required this.id,
    required this.name,
    this.description,
    required this.branchId,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });
}
