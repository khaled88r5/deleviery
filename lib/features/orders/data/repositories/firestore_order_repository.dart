import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_result.dart';
import '../../domain/entities/order_entity.dart';
import '../../domain/repositories/order_repository.dart';
import '../models/order_model.dart';

class FirestoreOrderRepository implements OrderRepository {
  final FirebaseFirestore? _customFirestore;
  final _ordersStreamCtrl = StreamController<List<OrderEntity>>.broadcast();
  List<OrderModel> _cachedOrders = [];
  bool _isInitialized = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _snapshotSub;

  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;
  bool get _hasFirebase => Firebase.apps.isNotEmpty;

  FirestoreOrderRepository({FirebaseFirestore? firestore})
    : _customFirestore = firestore {
    if (_hasFirebase) {
      _initFirestoreListener();
    } else {
      _isInitialized = true;
    }
  }

  @override
  Stream<List<OrderEntity>> get ordersStream => _ordersStreamCtrl.stream;

  void _initFirestoreListener() {
    try {
      _snapshotSub = _firestore
          .collection('orders')
          .snapshots()
          .listen(
            (snapshot) {
              final list = <OrderModel>[];
              for (final doc in snapshot.docs) {
                try {
                  final data = doc.data();
                  // Check that this is a valid order document and not an empty placeholder
                  if (data.containsKey('customer_name') &&
                      data.containsKey('status')) {
                    final json = Map<String, dynamic>.from(data);
                    json['id'] = doc.id;
                    list.add(OrderModel.fromJson(json));
                  }
                } catch (e) {
                  debugPrint('⚠️ Error parsing order doc ${doc.id}: $e');
                }
              }

              if (!snapshot.metadata.isFromCache || list.isNotEmpty) {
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

      _cachedOrders = list;
      return Success(List<OrderEntity>.from(_cachedOrders));
    } catch (e) {
      if (_isInitialized && _cachedOrders.isNotEmpty) {
        return Success(List<OrderEntity>.from(_cachedOrders));
      }
      return const FailureResult(
        ServerFailure('تعذر تحميل البيانات. تحقق من الاتصال والصلاحيات.'),
      );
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
  Future<ApiResult<List<OrderEntity>>> getOrdersByDriverId(
    String driverId,
  ) async {
    final all = await getOrders();
    return all.fold(
      onSuccess: (list) {
        final filtered = list
            .where((o) => o.assignedDriverId == driverId)
            .toList();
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
      return const FailureResult(
        ServerFailure("تعذر حفظ التغيير. تحقق من الاتصال والصلاحيات."),
      );
    }
  }

  @override
  Future<ApiResult<OrderEntity>> updateOrder(OrderModel order) async {
    final all = order.toJson();
    return _updateExisting(order.id, {
      for (final key in const [
        'customer_name',
        'customer_phone',
        'delivery_address',
        'destination_lat',
        'destination_lng',
        'cod_amount',
        'delivery_notes',
        'zone',
        'updated_at',
      ])
        key: all[key],
    });
  }

  Future<ApiResult<OrderEntity>> _updateExisting(
    String id,
    Map<String, dynamic> changes, {
    OrderStatus? next,
    bool assigning = false,
  }) async {
    try {
      final ref = _firestore.collection('orders').doc(id);
      return await _firestore.runTransaction<ApiResult<OrderEntity>>((
        tx,
      ) async {
        final snapshot = await tx.get(ref);
        final data = snapshot.data();
        if (data == null) {
          return const FailureResult(NotFoundFailure('الطلب غير موجود.'));
        }
        final current = OrderModel.fromJson({...data, 'id': id});
        if (assigning &&
            current.status != OrderStatus.pending &&
            current.status != OrderStatus.assigned) {
          return const FailureResult(
            ValidationFailure('لا يمكن إسناد الطلب بعد بدء التوصيل.'),
          );
        }
        if (next != null) {
          final previous = current.status;
          if (previous == next) {
            return Success(current);
          }
          if (previous == OrderStatus.delivered ||
              previous == OrderStatus.failed ||
              (next == OrderStatus.pickedUp &&
                  previous != OrderStatus.assigned) ||
              (next == OrderStatus.delivered &&
                  previous != OrderStatus.pickedUp) ||
              (next == OrderStatus.failed &&
                  previous != OrderStatus.assigned &&
                  previous != OrderStatus.pickedUp)) {
            return const FailureResult(
              ValidationFailure('حالة الطلب اتغيرت. حدّث الطلب وحاول تاني.'),
            );
          }
        }
        final result = OrderModel.fromJson({...data, ...changes, 'id': id});
        if (next == OrderStatus.delivered && current.assignedDriverId != null) {
          final driver = _firestore
              .collection('drivers')
              .doc(current.assignedDriverId);
          final driverSnapshot = await tx.get(driver);
          if (!driverSnapshot.exists) {
            return const FailureResult(
              NotFoundFailure('السائق المسند إليه الطلب غير موجود.'),
            );
          }
          tx.update(driver, {
            'total_deliveries_completed': FieldValue.increment(1),
          });
        }
        tx.update(ref, changes);
        return Success(result);
      });
    } catch (e) {
      return const FailureResult(
        ServerFailure('تعذر حفظ التغيير. تحقق من الاتصال والصلاحيات.'),
      );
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
    if (paymentMethod != null) {
      updateData['payment_method'] = paymentMethod.name;
    }
    if (podReceiptUrl != null) updateData['pod_receipt_url'] = podReceiptUrl;
    if (driverNotes != null) updateData['driver_notes'] = driverNotes;
    if (status == OrderStatus.delivered) {
      updateData['delivered_at'] = now.toIso8601String();
    } else if (status == OrderStatus.pickedUp) {
      updateData['picked_up_at'] = now.toIso8601String();
    }

    return _updateExisting(orderId, updateData, next: status);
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

    return _updateExisting(orderId, updateData, assigning: true);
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
        if (order.assignedDriverId == fromDriverId &&
            order.status != OrderStatus.delivered) {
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
      return const FailureResult(
        ServerFailure("تعذر حفظ التغيير. تحقق من الاتصال والصلاحيات."),
      );
    }
    return const Success(null);
  }

  @override
  Future<ApiResult<void>> batchAssignOrders(
    Map<String, ({String driverId, String driverName})> assignments,
  ) async {
    final now = DateTime.now();
    try {
      return await _firestore.runTransaction<ApiResult<void>>((tx) async {
        final changes =
            <DocumentReference<Map<String, dynamic>>, Map<String, dynamic>>{};
        for (final entry in assignments.entries) {
          final ref = _firestore.collection('orders').doc(entry.key);
          final snapshot = await tx.get(ref);
          final status = snapshot.data()?['status'];
          if (status != OrderStatus.pending.name &&
              status != OrderStatus.assigned.name) {
            return const FailureResult(
              ValidationFailure(
                'أحد الطلبات غير موجود أو بدأ توصيله. حدّث الطلبات وحاول من جديد.',
              ),
            );
          }
          changes[ref] = {
            'assigned_driver_id': entry.value.driverId,
            'assigned_driver_name': entry.value.driverName,
            'status': OrderStatus.assigned.name,
            'assigned_at': now.toIso8601String(),
            'updated_at': now.toIso8601String(),
          };
        }
        for (final entry in changes.entries) {
          tx.update(entry.key, entry.value);
        }
        return const Success(null);
      });
    } catch (e) {
      debugPrint('⚠️ Firestore batchAssignOrders error: $e');
      return const FailureResult(
        ServerFailure("تعذر حفظ التغيير. تحقق من الاتصال والصلاحيات."),
      );
    }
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
        batch.update(ref, {
          'delivery_sequence': i + 1,
          'updated_at': DateTime.now().toIso8601String(),
        });
      }
      await batch.commit();
    } catch (e) {
      debugPrint('⚠️ Firestore reorderDriverOrders error: $e');
      return const FailureResult(
        ServerFailure("تعذر حفظ التغيير. تحقق من الاتصال والصلاحيات."),
      );
    }
    return const Success(null);
  }

  @override
  Future<ApiResult<void>> deleteOrder(String id) async {
    try {
      await _firestore.collection('orders').doc(id).delete();
    } catch (e) {
      debugPrint('⚠️ Firestore deleteOrder error: $e');
      return const FailureResult(
        ServerFailure('تعذر حذف الطلب. تحقق من الاتصال والصلاحيات.'),
      );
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
