class Branch {
  final String id;
  final String name;
  final String address;
  final String city;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Branch({
    required this.id,
    required this.name,
    required this.address,
    required this.city,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });
}
