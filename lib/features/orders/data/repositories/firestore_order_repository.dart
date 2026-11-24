import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_result.dart';
import '../../domain/entities/order_entity.dart';
import '../../domain/repositories/order_repository.dart';
import '../datasources/mock_orders_data.dart';
import '../models/order_model.dart';

class FirestoreOrderRepository implements OrderRepository {
  final FirebaseFirestore? _customFirestore;
  final _ordersStreamCtrl = StreamController<List<OrderEntity>>.broadcast();
  List<OrderModel> _cachedOrders = [];
  bool _isSeeding = false;
  bool _isInitialized = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _snapshotSub;

  FirebaseFirestore get _firestore => _customFirestore ?? FirebaseFirestore.instance;
  bool get _hasFirebase => Firebase.apps.isNotEmpty;

  FirestoreOrderRepository({FirebaseFirestore? firestore})
      : _customFirestore = firestore {
    if (_hasFirebase) {
      _initFirestoreListener();
    } else {
      _cachedOrders = MockOrdersData.getInitialOrders();
      _isInitialized = true;
    }
  }

  @override
  Stream<List<OrderEntity>> get ordersStream => _ordersStreamCtrl.stream;

  void _initFirestoreListener() {
    try {
      _snapshotSub = _firestore.collection('orders').snapshots().listen(
        (snapshot) {
          final list = <OrderModel>[];
          for (final doc in snapshot.docs) {
            try {
              final data = doc.data();
              // Check that this is a valid order document and not an empty placeholder
              if (data.containsKey('customer_name') && data.containsKey('status')) {
                final json = Map<String, dynamic>.from(data);
                json['id'] = doc.id;
                list.add(OrderModel.fromJson(json));
              }
            } catch (e) {
              debugPrint('⚠️ Error parsing order doc ${doc.id}: $e');
            }
          }

          if (list.isEmpty && !_isSeeding && !_isInitialized) {
            _seedInitialOrders();
          } else {
            _cachedOrders = list;
            _isInitialized = true;
            _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
          }
        },
        onError: (error) {
          debugPrint('⚠️ Firestore orders stream error: $error');
        },
      );
    } catch (e) {
      debugPrint('⚠️ Failed to initialize Firestore orders listener: $e');
    }
  }

  Future<void> _seedInitialOrders() async {
    if (_isSeeding) return;
    _isSeeding = true;
    try {
      debugPrint('🌱 Seeding initial orders to Cloud Firestore collection "orders"...');
      final initialOrders = MockOrdersData.getInitialOrders();
      final batch = _firestore.batch();
      for (final order in initialOrders) {
        final docRef = _firestore.collection('orders').doc(order.id);
        batch.set(docRef, order.toJson());
      }
      await batch.commit();
      _cachedOrders = initialOrders;
      _isInitialized = true;
      _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
      debugPrint('✅ Successfully seeded ${initialOrders.length} orders into Cloud Firestore!');
    } catch (e) {
      debugPrint('⚠️ Firestore auto-seeding note: $e');
      if (_cachedOrders.isEmpty) {
        _cachedOrders = MockOrdersData.getInitialOrders();
        _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
      }
    } finally {
      _isSeeding = false;
    }
  }

  @override
  Future<ApiResult<List<OrderEntity>>> getOrders() async {
    try {
      if (_cachedOrders.isNotEmpty) {
        return Success(List<OrderEntity>.from(_cachedOrders));
      }

      final snapshot = await _firestore.collection('orders').get();
      final list = <OrderModel>[];
      for (final doc in snapshot.docs) {
        try {
          final data = doc.data();
          if (data.containsKey('customer_name') && data.containsKey('status')) {
            final json = Map<String, dynamic>.from(data);
            json['id'] = doc.id;
            list.add(OrderModel.fromJson(json));
          }
        } catch (_) {}
      }

      if (list.isEmpty) {
        await _seedInitialOrders();
        return Success(List<OrderEntity>.from(_cachedOrders));
      }

      _cachedOrders = list;
      return Success(List<OrderEntity>.from(_cachedOrders));
    } catch (e) {
      debugPrint('⚠️ Firestore getOrders error: $e. Falling back to cached orders.');
      if (_cachedOrders.isEmpty) {
        _cachedOrders = MockOrdersData.getInitialOrders();
      }
      return Success(List<OrderEntity>.from(_cachedOrders));
    }
  }

  @override
  Future<ApiResult<OrderEntity>> getOrderById(String id) async {
    try {
      final doc = await _firestore.collection('orders').doc(id).get();
      if (doc.exists && doc.data() != null) {
        final json = Map<String, dynamic>.from(doc.data()!);
        json['id'] = doc.id;
        final order = OrderModel.fromJson(json);
        return Success(order);
      }
    } catch (e) {
      debugPrint('⚠️ Firestore getOrderById error: $e');
    }

    final local = _cachedOrders.where((o) => o.id == id).firstOrNull;
    if (local != null) return Success(local);

    return const FailureResult(NotFoundFailure('الطلب غير موجود'));
  }

  @override
  Future<ApiResult<List<OrderEntity>>> getOrdersByDriverId(String driverId) async {
    final all = await getOrders();
    return all.fold(
      onSuccess: (list) {
        final filtered = list.where((o) => o.assignedDriverId == driverId).toList();
        return Success(filtered);
      },
      onError: (f) => FailureResult(f),
    );
  }

  @override
  Future<ApiResult<OrderEntity>> createOrder(OrderModel order) async {
    try {
      await _firestore.collection('orders').doc(order.id).set(order.toJson());
      // Update local cache immediately
      _cachedOrders.removeWhere((o) => o.id == order.id);
      _cachedOrders.insert(0, order);
      _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
      return Success(order);
    } catch (e) {
      debugPrint('⚠️ Firestore createOrder error: $e');
      _cachedOrders.insert(0, order);
      _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
      return Success(order);
    }
  }

  @override
  Future<ApiResult<OrderEntity>> updateOrder(OrderModel order) async {
    try {
      await _firestore.collection('orders').doc(order.id).set(
        order.toJson(),
        SetOptions(merge: true),
      );
      final index = _cachedOrders.indexWhere((o) => o.id == order.id);
      if (index != -1) {
        _cachedOrders[index] = order;
      } else {
        _cachedOrders.add(order);
      }
      _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
      return Success(order);
    } catch (e) {
      debugPrint('⚠️ Firestore updateOrder error: $e');
      final index = _cachedOrders.indexWhere((o) => o.id == order.id);
      if (index != -1) _cachedOrders[index] = order;
      _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
      return Success(order);
    }
  }

  @override
  Future<ApiResult<OrderEntity>> updateOrderStatus(
    String orderId,
    OrderStatus status, {
    String? failureReason,
    PaymentMethod? paymentMethod,
    String? podReceiptUrl,
    String? driverNotes,
  }) async {
    final now = DateTime.now();
    final updateData = <String, dynamic>{
      'status': status.name,
      'updated_at': now.toIso8601String(),
    };
    if (failureReason != null) updateData['failure_reason'] = failureReason;
    if (paymentMethod != null) updateData['payment_method'] = paymentMethod.name;
    if (podReceiptUrl != null) updateData['pod_receipt_url'] = podReceiptUrl;
    if (driverNotes != null) updateData['driver_notes'] = driverNotes;
    if (status == OrderStatus.delivered) {
      updateData['delivered_at'] = now.toIso8601String();
    } else if (status == OrderStatus.pickedUp) {
      updateData['picked_up_at'] = now.toIso8601String();
    }

    try {
      await _firestore.collection('orders').doc(orderId).set(
        updateData,
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('⚠️ Firestore updateOrderStatus error: $e');
    }

    // Apply to local cache
    final index = _cachedOrders.indexWhere((o) => o.id == orderId);
    if (index != -1) {
      final existing = _cachedOrders[index];
      final updated = existing.copyWith(
        status: status,
        updatedAt: now,
        failureReason: failureReason ?? existing.failureReason,
        paymentMethod: paymentMethod ?? existing.paymentMethod,
        podReceiptUrl: podReceiptUrl ?? existing.podReceiptUrl,
        driverNotes: driverNotes ?? existing.driverNotes,
        deliveredAt: status == OrderStatus.delivered ? now : existing.deliveredAt,
        pickedUpAt: status == OrderStatus.pickedUp ? now : existing.pickedUpAt,
      );
      _cachedOrders[index] = updated;
      _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
      return Success(updated);
    }

    return const FailureResult(NotFoundFailure('الطلب غير موجود لتحديث حالته'));
  }

  @override
  Future<ApiResult<OrderEntity>> assignOrder(
    String orderId,
    String driverId,
    String driverName,
  ) async {
    final now = DateTime.now();
    final updateData = <String, dynamic>{
      'assigned_driver_id': driverId,
      'assigned_driver_name': driverName,
      'status': OrderStatus.assigned.name,
      'assigned_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    };

    try {
      await _firestore.collection('orders').doc(orderId).set(
        updateData,
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('⚠️ Firestore assignOrder error: $e');
    }

    final index = _cachedOrders.indexWhere((o) => o.id == orderId);
    if (index != -1) {
      final existing = _cachedOrders[index];
      final updated = existing.copyWith(
        assignedDriverId: driverId,
        assignedDriverName: driverName,
        status: OrderStatus.assigned,
        assignedAt: now,
        updatedAt: now,
      );
      _cachedOrders[index] = updated;
      _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
      return Success(updated);
    }

    return const FailureResult(NotFoundFailure('الطلب غير موجود للإسناد'));
  }

  @override
  Future<ApiResult<void>> reassignAllOrders({
    required String fromDriverId,
    required String toDriverId,
    required String toDriverName,
  }) async {
    final now = DateTime.now();
    try {
      final batch = _firestore.batch();
      for (final order in _cachedOrders) {
        if (order.assignedDriverId == fromDriverId && order.status != OrderStatus.delivered) {
          final ref = _firestore.collection('orders').doc(order.id);
          batch.update(ref, {
            'assigned_driver_id': toDriverId,
            'assigned_driver_name': toDriverName,
            'updated_at': now.toIso8601String(),
          });
        }
      }
      await batch.commit();
    } catch (e) {
      debugPrint('⚠️ Firestore reassignAllOrders error: $e');
    }

    for (int i = 0; i < _cachedOrders.length; i++) {
      if (_cachedOrders[i].assignedDriverId == fromDriverId &&
          _cachedOrders[i].status != OrderStatus.delivered) {
        _cachedOrders[i] = _cachedOrders[i].copyWith(
          assignedDriverId: toDriverId,
          assignedDriverName: toDriverName,
          updatedAt: now,
        );
      }
    }
    _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
    return const Success(null);
  }

  @override
  Future<ApiResult<void>> batchAssignOrders(
    Map<String, ({String driverId, String driverName})> assignments,
  ) async {
    final now = DateTime.now();
    try {
      final batch = _firestore.batch();
      assignments.forEach((orderId, driver) {
        final ref = _firestore.collection('orders').doc(orderId);
        batch.set(ref, {
          'assigned_driver_id': driver.driverId,
          'assigned_driver_name': driver.driverName,
          'status': OrderStatus.assigned.name,
          'assigned_at': now.toIso8601String(),
          'updated_at': now.toIso8601String(),
        }, SetOptions(merge: true));
      });
      await batch.commit();
    } catch (e) {
      debugPrint('⚠️ Firestore batchAssignOrders error: $e');
    }

    assignments.forEach((orderId, driver) {
      final idx = _cachedOrders.indexWhere((o) => o.id == orderId);
      if (idx != -1) {
        _cachedOrders[idx] = _cachedOrders[idx].copyWith(
          assignedDriverId: driver.driverId,
          assignedDriverName: driver.driverName,
          status: OrderStatus.assigned,
          assignedAt: now,
          updatedAt: now,
        );
      }
    });
    _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
    return const Success(null);
  }

  @override
  Future<ApiResult<void>> reorderDriverOrders(
    String driverId,
    List<String> orderedOrderIds,
  ) async {
    try {
      final batch = _firestore.batch();
      for (int i = 0; i < orderedOrderIds.length; i++) {
        final ref = _firestore.collection('orders').doc(orderedOrderIds[i]);
        batch.set(ref, {
          'delivery_sequence': i + 1,
          'updated_at': DateTime.now().toIso8601String(),
        }, SetOptions(merge: true));
      }
      await batch.commit();
    } catch (e) {
      debugPrint('⚠️ Firestore reorderDriverOrders error: $e');
    }

    for (int i = 0; i < orderedOrderIds.length; i++) {
      final idx = _cachedOrders.indexWhere((o) => o.id == orderedOrderIds[i]);
      if (idx != -1) {
        _cachedOrders[idx] = _cachedOrders[idx].copyWith(deliverySequence: i + 1);
      }
    }
    _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
    return const Success(null);
  }

  @override
  Future<ApiResult<void>> deleteOrder(String id) async {
    try {
      await _firestore.collection('orders').doc(id).delete();
    } catch (e) {
      debugPrint('⚠️ Firestore deleteOrder error: $e');
    }
    _cachedOrders.removeWhere((o) => o.id == id);
    _ordersStreamCtrl.add(List<OrderEntity>.from(_cachedOrders));
    return const Success(null);
  }

  void dispose() {
    _snapshotSub?.cancel();
    _ordersStreamCtrl.close();
  }
}
