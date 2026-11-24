import 'package:flutter_test/flutter_test.dart';
import 'package:deleviery/features/orders/data/models/order_model.dart';
import 'package:deleviery/features/orders/domain/entities/order_entity.dart';

void main() {
  group('OrderModel JSON Serialization', () {
    test('Serializes to JSON and deserializes back faithfully', () {
      final now = DateTime.now();

      final original = OrderModel(
        id: 'ORD-999',
        trackingNumber: 'TRK-999',
        customerName: 'Samir Mostafa',
        customerPhone: '+20 100 999 8888',
        deliveryAddress: 'Pyramids Road, Giza',
        deliveryNotes: 'Building 12, Floor 3',
        destinationLat: 29.9792,
        destinationLng: 31.1342,
        status: OrderStatus.pickedUp,
        assignedDriverId: 'DRV-102',
        assignedDriverName: 'Youssef Taha',
        createdAt: now,
        updatedAt: now,
        packageDescription: 'Camera Drone Kit',
        packageWeightKg: 2.5,
        codAmount: 180.0,
        zone: 'Giza - Pyramids & West',
      );

      final json = original.toJson();
      expect(json['id'], 'ORD-999');
      expect(json['status'], 'pickedUp');
      expect(json['cod_amount'], 180.0);

      final restored = OrderModel.fromJson(json);
      expect(restored.id, original.id);
      expect(restored.trackingNumber, original.trackingNumber);
      expect(restored.destinationLat, original.destinationLat);
      expect(restored.destinationLng, original.destinationLng);
      expect(restored.status, OrderStatus.pickedUp);
      expect(restored.isActive, isTrue);
      expect(restored.isDelivered, isFalse);
    });
  });
}
