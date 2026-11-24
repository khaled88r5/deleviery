import '../../domain/entities/order_entity.dart';

class OrderModel extends OrderEntity {
  const OrderModel({
    required super.id,
    required super.trackingNumber,
    required super.customerName,
    required super.customerPhone,
    required super.deliveryAddress,
    super.deliveryNotes = '',
    required super.destinationLat,
    required super.destinationLng,
    required super.status,
    super.assignedDriverId,
    super.assignedDriverName,
    required super.createdAt,
    required super.updatedAt,
    super.assignedAt,
    super.pickedUpAt,
    super.deliveredAt,
    super.failureReason,
    super.packageDescription = 'Standard Parcel',
    super.packageWeightKg = 1.0,
    super.codAmount = 0.0,
    required super.zone,
    super.deliverySequence,
    super.paymentMethod,
    super.podReceiptUrl,
    super.driverNotes,
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    return OrderModel(
      id: json['id'] as String,
      trackingNumber: json['tracking_number'] as String,
      customerName: json['customer_name'] as String,
      customerPhone: json['customer_phone'] as String,
      deliveryAddress: json['delivery_address'] as String,
      deliveryNotes: json['delivery_notes'] as String? ?? '',
      destinationLat: (json['destination_lat'] as num).toDouble(),
      destinationLng: (json['destination_lng'] as num).toDouble(),
      status: _statusFromString(json['status'] as String?),
      assignedDriverId: json['assigned_driver_id'] as String?,
      assignedDriverName: json['assigned_driver_name'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      assignedAt: json['assigned_at'] != null ? DateTime.parse(json['assigned_at'] as String) : null,
      pickedUpAt: json['picked_up_at'] != null ? DateTime.parse(json['picked_up_at'] as String) : null,
      deliveredAt: json['delivered_at'] != null ? DateTime.parse(json['delivered_at'] as String) : null,
      failureReason: json['failure_reason'] as String?,
      packageDescription: json['package_description'] as String? ?? 'Standard Parcel',
      packageWeightKg: (json['package_weight_kg'] as num?)?.toDouble() ?? 1.0,
      codAmount: (json['cod_amount'] as num?)?.toDouble() ?? 0.0,
      zone: json['zone'] as String? ?? 'Cairo - Central & Giza',
      deliverySequence: json['delivery_sequence'] as int?,
      paymentMethod: _paymentMethodFromString(json['payment_method'] as String?),
      podReceiptUrl: json['pod_receipt_url'] as String?,
      driverNotes: json['driver_notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tracking_number': trackingNumber,
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'delivery_address': deliveryAddress,
      'delivery_notes': deliveryNotes,
      'destination_lat': destinationLat,
      'destination_lng': destinationLng,
      'status': status.name,
      'assigned_driver_id': assignedDriverId,
      'assigned_driver_name': assignedDriverName,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'assigned_at': assignedAt?.toIso8601String(),
      'picked_up_at': pickedUpAt?.toIso8601String(),
      'delivered_at': deliveredAt?.toIso8601String(),
      'failure_reason': failureReason,
      'package_description': packageDescription,
      'package_weight_kg': packageWeightKg,
      'cod_amount': codAmount,
      'zone': zone,
      'delivery_sequence': deliverySequence,
      'payment_method': paymentMethod?.name,
      'pod_receipt_url': podReceiptUrl,
      'driver_notes': driverNotes,
    };
  }

  OrderModel copyWith({
    String? id,
    String? trackingNumber,
    String? customerName,
    String? customerPhone,
    String? deliveryAddress,
    String? deliveryNotes,
    double? destinationLat,
    double? destinationLng,
    OrderStatus? status,
    String? assignedDriverId,
    String? assignedDriverName,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? assignedAt,
    DateTime? pickedUpAt,
    DateTime? deliveredAt,
    String? failureReason,
    String? packageDescription,
    double? packageWeightKg,
    double? codAmount,
    String? zone,
    int? deliverySequence,
    PaymentMethod? paymentMethod,
    String? podReceiptUrl,
    String? driverNotes,
  }) {
    return OrderModel(
      id: id ?? this.id,
      trackingNumber: trackingNumber ?? this.trackingNumber,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      deliveryNotes: deliveryNotes ?? this.deliveryNotes,
      destinationLat: destinationLat ?? this.destinationLat,
      destinationLng: destinationLng ?? this.destinationLng,
      status: status ?? this.status,
      assignedDriverId: assignedDriverId ?? this.assignedDriverId,
      assignedDriverName: assignedDriverName ?? this.assignedDriverName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      assignedAt: assignedAt ?? this.assignedAt,
      pickedUpAt: pickedUpAt ?? this.pickedUpAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
      failureReason: failureReason ?? this.failureReason,
      packageDescription: packageDescription ?? this.packageDescription,
      packageWeightKg: packageWeightKg ?? this.packageWeightKg,
      codAmount: codAmount ?? this.codAmount,
      zone: zone ?? this.zone,
      deliverySequence: deliverySequence ?? this.deliverySequence,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      podReceiptUrl: podReceiptUrl ?? this.podReceiptUrl,
      driverNotes: driverNotes ?? this.driverNotes,
    );
  }

  static OrderStatus _statusFromString(String? value) {
    switch (value) {
      case 'assigned':
        return OrderStatus.assigned;
      case 'pickedUp':
        return OrderStatus.pickedUp;
      case 'delivered':
        return OrderStatus.delivered;
      case 'failed':
        return OrderStatus.failed;
      case 'pending':
      default:
        return OrderStatus.pending;
    }
  }

  static PaymentMethod? _paymentMethodFromString(String? value) {
    if (value == null) return null;
    switch (value) {
      case 'cash':
        return PaymentMethod.cash;
      case 'instaPay':
        return PaymentMethod.instaPay;
      case 'bankWallet':
        return PaymentMethod.bankWallet;
      default:
        return null;
    }
  }
}
