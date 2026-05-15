// lib/models/models.dart

class UserModel {
  final int id;
  final String username;
  final String fullName;
  final String role;
  final String token;

  UserModel({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    required this.token,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
        id: json['userId'],
        username: json['username'],
        fullName: json['fullName'],
        role: json['role'],
        token: json['token'],
      );
}

class AssignmentModel {
  final int id;
  final String status;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final double totalDistanceKm;
  final List<OrderModel> orders;

  AssignmentModel({
    required this.id,
    required this.status,
    this.startedAt,
    this.completedAt,
    required this.totalDistanceKm,
    required this.orders,
  });

  factory AssignmentModel.fromJson(Map<String, dynamic> json) => AssignmentModel(
        id: json['id'],
        status: json['status'],
        startedAt: json['startedAt'] != null ? DateTime.parse(json['startedAt']) : null,
        completedAt: json['completedAt'] != null ? DateTime.parse(json['completedAt']) : null,
        totalDistanceKm: (json['totalDistanceKm'] ?? 0).toDouble(),
        orders: (json['orders'] as List? ?? [])
            .map((o) => OrderModel.fromJson(o))
            .toList(),
      );

  bool get isPending => status == 'PENDING';
  bool get isActive => status == 'ACTIVE';
  bool get isCompleted => status == 'COMPLETED';

  int get pendingOrderCount => orders.where((o) => o.status != 'COMPLETED').length;
  int get completedOrderCount => orders.where((o) => o.status == 'COMPLETED').length;
}

class OrderModel {
  final int id;
  final int orderIndex;
  final String recipientName;
  final String recipientPhone;
  final String deliveryAddress;
  final double addressLat;
  final double addressLng;
  final String? orderNote;
  final double amountToCollect;
  final String status;
  final DateTime? completedAt;

  OrderModel({
    required this.id,
    required this.orderIndex,
    required this.recipientName,
    required this.recipientPhone,
    required this.deliveryAddress,
    required this.addressLat,
    required this.addressLng,
    this.orderNote,
    required this.amountToCollect,
    required this.status,
    this.completedAt,
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) => OrderModel(
        id: json['id'],
        orderIndex: json['orderIndex'],
        recipientName: json['recipientName'],
        recipientPhone: json['recipientPhone'] ?? '',
        deliveryAddress: json['deliveryAddress'],
        addressLat: (json['addressLat'] ?? 0).toDouble(),
        addressLng: (json['addressLng'] ?? 0).toDouble(),
        orderNote: json['orderNote'],
        amountToCollect: (json['amountToCollect'] ?? 0).toDouble(),
        status: json['status'],
        completedAt: json['completedAt'] != null ? DateTime.parse(json['completedAt']) : null,
      );

  bool get isPending => status == 'PENDING' || status == 'DELIVERING';
  bool get isCompleted => status == 'COMPLETED';
}

// Ping buffer khi mất mạng
class PingBuffer {
  final int assignmentId;
  final double lat;
  final double lng;
  final double? accuracy;
  final double? speed;
  final int? battery;
  final int timestamp;

  PingBuffer({
    required this.assignmentId,
    required this.lat,
    required this.lng,
    this.accuracy,
    this.speed,
    this.battery,
    required this.timestamp,
  });

  // Compact JSON để tiết kiệm bandwidth
  Map<String, dynamic> toJson() => {
        'assignmentId': assignmentId,
        'lat': double.parse(lat.toStringAsFixed(6)), // 6 decimal = ~0.1m precision
        'lng': double.parse(lng.toStringAsFixed(6)),
        if (accuracy != null) 'acc': accuracy!.toStringAsFixed(1),
        if (speed != null) 'spd': speed!.toStringAsFixed(1),
        if (battery != null) 'bat': battery,
        'ts': timestamp,
      };
}
