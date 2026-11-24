enum OrderStatus {
  pending,    // Created, awaiting driver assignment
  assigned,   // Assigned to a driver
  pickedUp,   // Picked up from sender/hub by driver
  delivered,  // Successfully delivered to customer
  failed,     // Delivery failed (customer unavailable, wrong address, etc.)
}

enum PaymentMethod {
  cash,       // كاش (نقداً)
  instaPay,   // تحويل إنستاباي
  bankWallet, // محفظة بنكية / إلكترونية (فودافون كاش، محفظة البنك، إلخ)
}

class OrderEntity {
  final String id;
  final String trackingNumber;
  final String customerName;
  final String customerPhone;
  final String deliveryAddress;
  final String deliveryNotes;
  final double destinationLat;
  final double destinationLng;
  final OrderStatus status;
  final String? assignedDriverId;
  final String? assignedDriverName;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? assignedAt;
  final DateTime? pickedUpAt;
  final DateTime? deliveredAt;
  final String? failureReason;
  final String packageDescription;
  final double packageWeightKg;
  final double codAmount; // Cash On Delivery
  final String zone;
  final int? deliverySequence;
  final PaymentMethod? paymentMethod;
  final String? podReceiptUrl;
  final String? driverNotes;

  const OrderEntity({
    required this.id,
    required this.trackingNumber,
    required this.customerName,
    required this.customerPhone,
    required this.deliveryAddress,
    this.deliveryNotes = '',
    required this.destinationLat,
    required this.destinationLng,
    required this.status,
    this.assignedDriverId,
    this.assignedDriverName,
    required this.createdAt,
    required this.updatedAt,
    this.assignedAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.failureReason,
    this.packageDescription = 'Standard Parcel',
    this.packageWeightKg = 1.0,
    this.codAmount = 0.0,
    required this.zone,
    this.deliverySequence,
    this.paymentMethod,
    this.podReceiptUrl,
    this.driverNotes,
  });

  bool get isPending => status == OrderStatus.pending;
  bool get isAssigned => status == OrderStatus.assigned;
  bool get isPickedUp => status == OrderStatus.pickedUp;
  bool get isDelivered => status == OrderStatus.delivered;
  bool get isFailed => status == OrderStatus.failed;
  bool get isActive => status == OrderStatus.assigned || status == OrderStatus.pickedUp;

  bool get isPaidInCash => paymentMethod == PaymentMethod.cash;
  bool get isPaidDigitally => paymentMethod == PaymentMethod.instaPay || paymentMethod == PaymentMethod.bankWallet;

  String get paymentMethodArabicLabel {
    switch (paymentMethod) {
      case PaymentMethod.cash:
        return 'كاش (نقداً)';
      case PaymentMethod.instaPay:
        return 'إنستاباي (InstaPay)';
      case PaymentMethod.bankWallet:
        return 'محفظة بنكية / إلكترونية';
      case null:
        return 'غير محدد';
    }
  }
}
