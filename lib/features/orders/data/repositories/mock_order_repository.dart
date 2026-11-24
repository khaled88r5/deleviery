import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_result.dart';
import '../../domain/entities/order_entity.dart';
import '../../domain/repositories/order_repository.dart';
import '../datasources/mock_orders_data.dart';
import '../models/order_model.dart';

class MockOrderRepository implements OrderRepository {
  final List<OrderModel> _orders = [];
  final Duration simulatedDelay;
  bool _isInitialized = false;

  MockOrderRepository({this.simulatedDelay = const Duration(milliseconds: 50)}) {
    _orders.addAll(MockOrdersData.getInitialOrders());
    _initPersistence();
  }

  Future<void> _initPersistence() async {
    if (_isInitialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('saved_orders_store_v1');
      if (saved != null && saved.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(saved);
        if (decoded.isNotEmpty) {
          _orders.clear();
          for (final item in decoded) {
            _orders.add(OrderModel.fromJson(item as Map<String, dynamic>));
          }
          _isInitialized = true;
          return;
        }
      }
    } catch (e) {
      debugPrint('Error loading saved orders: $e');
    }

    if (_orders.isEmpty) {
      _orders.addAll(MockOrdersData.getInitialOrders());
      _persistOrders();
    }
    _isInitialized = true;
  }

  Future<void> _persistOrders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _orders.map((o) => o.toJson()).toList();
      await prefs.setString('saved_orders_store_v1', jsonEncode(list));
    } catch (e) {
      debugPrint('Error persisting orders: $e');
    }
  }

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
  }

  @override
  Stream<List<OrderEntity>>? get ordersStream => null;

  @override
  Future<ApiResult<List<OrderEntity>>> getOrders() async {
    await _delay();
    if (!_isInitialized) {
      await _initPersistence();
    }
    return Success(List<OrderEntity>.from(_orders));
  }

  @override
  Future<ApiResult<OrderEntity>> getOrderById(String id) async {
    await _delay();
    if (!_isInitialized) await _initPersistence();
    final index = _orders.indexWhere((o) => o.id == id);
    if (index != -1) {
      return Success(_orders[index]);
    }
    return const FailureResult(NotFoundFailure('Order not found'));
  }

  @override
  Future<ApiResult<List<OrderEntity>>> getOrdersByDriverId(String driverId) async {
    await _delay();
    if (!_isInitialized) await _initPersistence();
    final filtered = _orders.where((o) => o.assignedDriverId == driverId).toList();
    return Success(filtered);
  }

  @override
  Future<ApiResult<OrderEntity>> createOrder(OrderModel order) async {
    await _delay();
    if (!_isInitialized) await _initPersistence();
    _orders.insert(0, order);
    await _persistOrders();
    return Success(order);
  }

  @override
  Future<ApiResult<OrderEntity>> updateOrder(OrderModel order) async {
    await _delay();
    if (!_isInitialized) await _initPersistence();
    final index = _orders.indexWhere((o) => o.id == order.id);
    if (index != -1) {
      final updated = order.copyWith(updatedAt: DateTime.now());
      _orders[index] = updated;
      await _persistOrders();
      return Success(updated);
    }
    return const FailureResult(NotFoundFailure('Order not found'));
  }

  @override
  Future<ApiResult<void>> reorderDriverOrders(
    String driverId,
    List<String> orderedOrderIds,
  ) async {
    await _delay();
    if (!_isInitialized) await _initPersistence();
    final now = DateTime.now();
    for (int seq = 0; seq < orderedOrderIds.length; seq++) {
      final orderId = orderedOrderIds[seq];
      final index = _orders.indexWhere((o) => o.id == orderId);
      if (index != -1) {
        _orders[index] = _orders[index].copyWith(
          deliverySequence: seq + 1,
          updatedAt: now,
        );
      }
    }
    await _persistOrders();
    return const Success(null);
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
    await _delay();
    if (!_isInitialized) await _initPersistence();
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index != -1) {
      final existing = _orders[index];
      final now = DateTime.now();
      final updated = existing.copyWith(
        status: status,
        updatedAt: now,
        pickedUpAt: status == OrderStatus.pickedUp ? (existing.pickedUpAt ?? now) : existing.pickedUpAt,
        deliveredAt: status == OrderStatus.delivered ? (existing.deliveredAt ?? now) : existing.deliveredAt,
        failureReason: status == OrderStatus.failed ? failureReason : null,
        paymentMethod: paymentMethod ?? existing.paymentMethod,
        podReceiptUrl: podReceiptUrl ?? existing.podReceiptUrl,
        driverNotes: driverNotes ?? existing.driverNotes,
      );
      _orders[index] = updated;
      await _persistOrders();
      return Success(updated);
    }
    return const FailureResult(NotFoundFailure('Order not found'));
  }

  @override
  Future<ApiResult<OrderEntity>> assignOrder(
    String orderId,
    String driverId,
    String driverName,
  ) async {
    await _delay();
    if (!_isInitialized) await _initPersistence();
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index != -1) {
      final existing = _orders[index];
      final now = DateTime.now();
      final updated = existing.copyWith(
        assignedDriverId: driverId,
        assignedDriverName: driverName,
        status: OrderStatus.assigned,
        assignedAt: now,
        updatedAt: now,
      );
      _orders[index] = updated;
      await _persistOrders();
      return Success(updated);
    }
    return const FailureResult(NotFoundFailure('Order not found'));
  }

  @override
  Future<ApiResult<void>> reassignAllOrders({
    required String fromDriverId,
    required String toDriverId,
    required String toDriverName,
  }) async {
    await _delay();
    if (!_isInitialized) await _initPersistence();
    final now = DateTime.now();
    for (int i = 0; i < _orders.length; i++) {
      if (_orders[i].assignedDriverId == fromDriverId &&
          (_orders[i].status == OrderStatus.assigned || _orders[i].status == OrderStatus.pickedUp)) {
        _orders[i] = _orders[i].copyWith(
          assignedDriverId: toDriverId,
          assignedDriverName: toDriverName,
          updatedAt: now,
        );
      }
    }
    await _persistOrders();
    return const Success(null);
  }

  @override
  Future<ApiResult<void>> batchAssignOrders(
    Map<String, ({String driverId, String driverName})> assignments,
  ) async {
    await _delay();
    if (!_isInitialized) await _initPersistence();
    final now = DateTime.now();
    for (final entry in assignments.entries) {
      final index = _orders.indexWhere((o) => o.id == entry.key);
      if (index != -1) {
        _orders[index] = _orders[index].copyWith(
          assignedDriverId: entry.value.driverId,
          assignedDriverName: entry.value.driverName,
          status: OrderStatus.assigned,
          assignedAt: now,
          updatedAt: now,
        );
      }
    }
    await _persistOrders();
    return const Success(null);
  }

  @override
  Future<ApiResult<void>> deleteOrder(String id) async {
    await _delay();
    if (!_isInitialized) await _initPersistence();
    _orders.removeWhere((o) => o.id == id);
    await _persistOrders();
    return const Success(null);
  }
}
