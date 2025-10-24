import 'package:equatable/equatable.dart';

/// Domain entity representing a sale.
class Sale extends Equatable {
  final String id;
  final String userId;
  final String branchId;
  final String warehouseId;
  final double total;
  final String status; // e.g. 'draft', 'confirmed'
  final String? createdAt;
  final String? updatedAt;
  final String? paymentMethod;
  final List<SaleItem> items;

  const Sale({
    required this.id,
    required this.userId,
    required this.branchId,
    required this.warehouseId,
    required this.total,
    required this.status,
    this.createdAt,
    this.updatedAt,
    this.paymentMethod,
    required this.items,
  });

  Sale copyWith({
    String? id,
    String? userId,
    String? branchId,
    String? warehouseId,
    double? total,
    String? status,
    String? createdAt,
    String? updatedAt,
    String? paymentMethod,
    List<SaleItem>? items,
  }) {
    return Sale(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      branchId: branchId ?? this.branchId,
      warehouseId: warehouseId ?? this.warehouseId,
      total: total ?? this.total,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      items: items ?? this.items,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'branch_id': branchId,
      'warehouse_id': warehouseId,
      'total': total,
      'status': status,
      'payment_method': paymentMethod,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'items': items.map((i) => i.toMap()).toList(),
    };
  }

  static Sale fromMap(Map<String, dynamic> m) {
    final itemsRaw = m['items'];
    List<SaleItem> itemsList = [];
    if (itemsRaw is List) {
      itemsList = itemsRaw.map((e) => SaleItem.fromMap(Map<String, dynamic>.from(e))).toList();
    } else {
      // Items may be stored in separate table; caller should load items separately.
      itemsList = [];
    }
    return Sale(
      id: m['id']?.toString() ?? '',
      userId: m['user_id']?.toString() ?? '',
      branchId: m['branch_id']?.toString() ?? '',
      warehouseId: m['warehouse_id']?.toString() ?? '',
      total: (m['total'] is num) ? (m['total'] as num).toDouble() : double.tryParse(m['total']?.toString() ?? '0') ?? 0.0,
      status: m['status']?.toString() ?? 'draft',
      createdAt: m['created_at']?.toString(),
      updatedAt: m['updated_at']?.toString(),
      paymentMethod: (m['payment_method'] ?? m['paymentMethod'])?.toString(),
      items: itemsList,
    );
  }

  @override
  List<Object?> get props => [id, userId, branchId, warehouseId, total, status, createdAt, updatedAt, paymentMethod, items.map((i) => i.toMap()).toList()];
}

class SaleItem {
  final String productId;
  final int quantity;
  final double price;

  SaleItem({required this.productId, required this.quantity, required this.price});

  Map<String, dynamic> toMap() => {
        'product_id': productId,
        'quantity': quantity,
        'price': price,
      };

  static SaleItem fromMap(Map<String, dynamic> m) {
    return SaleItem(
      productId: m['product_id']?.toString() ?? '',
      quantity: (m['quantity'] is int) ? m['quantity'] as int : int.tryParse(m['quantity']?.toString() ?? '0') ?? 0,
      price: (m['price'] is num) ? (m['price'] as num).toDouble() : double.tryParse(m['price']?.toString() ?? '0') ?? 0.0,
    );
  }
}
