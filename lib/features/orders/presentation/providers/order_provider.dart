import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/live_location_sync_service.dart';
import '../../../../features/notifications/presentation/providers/notification_provider.dart';
import '../../domain/entities/order_entity.dart';
import '../../domain/repositories/order_repository.dart';
import '../../data/models/order_model.dart';

enum OrderSortBy {
  newest,
  oldest,
  codHighToLow,
  customerName,
}

class OrderProvider extends ChangeNotifier {
  final OrderRepository orderRepository;

  List<OrderEntity> _orders = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _searchQuery = '';
  OrderStatus? _selectedStatusFilter;
  String? _selectedZoneFilter;
  OrderSortBy _sortBy = OrderSortBy.newest;
  StreamSubscription<List<OrderEntity>>? _ordersSub;

  OrderProvider({required this.orderRepository}) {
    loadOrders();
    _connectFirestoreStream();
    _connectCloudSync();
  }

  void _connectFirestoreStream() {
    _ordersSub?.cancel();
    _ordersSub = orderRepository.ordersStream?.listen((liveOrders) {
      if (liveOrders.isNotEmpty) {
        _orders = liveOrders;
        _isLoading = false;
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _ordersSub?.cancel();
    super.dispose();
  }

  void _connectCloudSync() {
    if (sl.isRegistered<LiveLocationSyncService>()) {
      final sync = sl<LiveLocationSyncService>();
      sync.onOrderCreated = applyCloudOrderCreate;
      sync.onOrderUpdated = applyCloudOrderUpdate;
      sync.onOrderStatusUpdated = applyCloudOrderStatusUpdate;
      sync.onOrderAssigned = applyCloudOrderAssigned;
    }
  }

  List<OrderEntity> get orders => _orders;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  OrderStatus? get selectedStatusFilter => _selectedStatusFilter;
  String? get selectedZoneFilter => _selectedZoneFilter;
  OrderSortBy get sortBy => _sortBy;

  List<OrderEntity> get filteredOrders {
    var result = _orders.where((order) {
      if (_selectedStatusFilter != null && order.status != _selectedStatusFilter) {
        return false;
      }
      if (_selectedZoneFilter != null && _selectedZoneFilter != 'All' && order.zone != _selectedZoneFilter) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchTrack = order.trackingNumber.toLowerCase().contains(q);
        final matchCust = order.customerName.toLowerCase().contains(q);
        final matchPhone = order.customerPhone.toLowerCase().contains(q);
        final matchAddr = order.deliveryAddress.toLowerCase().contains(q);
        return matchTrack || matchCust || matchPhone || matchAddr;
      }
      return true;
    }).toList();

    switch (_sortBy) {
      case OrderSortBy.newest:
        result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case OrderSortBy.oldest:
        result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        break;
      case OrderSortBy.codHighToLow:
        result.sort((a, b) => b.codAmount.compareTo(a.codAmount));
        break;
      case OrderSortBy.customerName:
        result.sort((a, b) => a.customerName.compareTo(b.customerName));
        break;
    }

    return result;
  }

  // Dashboard KPI metrics
  int get totalOrdersCount => _orders.length;
  int get pendingOrdersCount => _orders.where((o) => o.status == OrderStatus.pending).length;
  int get assignedOrdersCount => _orders.where((o) => o.status == OrderStatus.assigned).length;
  int get inTransitOrdersCount => _orders.where((o) => o.status == OrderStatus.pickedUp).length;
  int get deliveredOrdersCount => _orders.where((o) => o.status == OrderStatus.delivered).length;
  int get failedOrdersCount => _orders.where((o) => o.status == OrderStatus.failed).length;

  double get completionRate {
    final finished = deliveredOrdersCount + failedOrdersCount;
    if (finished == 0) return 100.0;
    return (deliveredOrdersCount / finished) * 100.0;
  }

  double get totalCodCollected =>
      _orders.where((o) => o.status == OrderStatus.delivered).fold(0.0, (sum, o) => sum + o.codAmount);

  double get pendingCodToCollect =>
      _orders.where((o) => o.status == OrderStatus.assigned || o.status == OrderStatus.pickedUp).fold(0.0, (sum, o) => sum + o.codAmount);

  // Financial collections breakdown by payment method
  double get totalCashCollected => _orders
      .where((o) => o.isDelivered && (o.paymentMethod == PaymentMethod.cash || o.paymentMethod == null))
      .fold(0.0, (sum, o) => sum + o.codAmount);

  double get totalDigitalCollected => _orders
      .where((o) => o.isDelivered && o.isPaidDigitally)
      .fold(0.0, (sum, o) => sum + o.codAmount);

  double get totalInstaPayCollected => _orders
      .where((o) => o.isDelivered && o.paymentMethod == PaymentMethod.instaPay)
      .fold(0.0, (sum, o) => sum + o.codAmount);

  double get totalBankWalletCollected => _orders
      .where((o) => o.isDelivered && o.paymentMethod == PaymentMethod.bankWallet)
      .fold(0.0, (sum, o) => sum + o.codAmount);

  // Date filtering helpers
  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<OrderEntity> getDeliveredOrdersForDate(DateTime date) {
    return _orders.where((o) {
      if (!o.isDelivered) return false;
      final checkDate = o.deliveredAt ?? o.updatedAt;
      return _isSameDay(checkDate, date);
    }).toList();
  }

  double getCodCollectedForDate(DateTime date) {
    return getDeliveredOrdersForDate(date).fold(0.0, (sum, o) => sum + o.codAmount);
  }

  double getCashCollectedForDate(DateTime date) {
    return getDeliveredOrdersForDate(date)
        .where((o) => o.paymentMethod == PaymentMethod.cash || o.paymentMethod == null)
        .fold(0.0, (sum, o) => sum + o.codAmount);
  }

  double getDigitalCollectedForDate(DateTime date) {
    return getDeliveredOrdersForDate(date)
        .where((o) => o.isPaidDigitally)
        .fold(0.0, (sum, o) => sum + o.codAmount);
  }

  double getInstaPayCollectedForDate(DateTime date) {
    return getDeliveredOrdersForDate(date)
        .where((o) => o.paymentMethod == PaymentMethod.instaPay)
        .fold(0.0, (sum, o) => sum + o.codAmount);
  }

  double getBankWalletCollectedForDate(DateTime date) {
    return getDeliveredOrdersForDate(date)
        .where((o) => o.paymentMethod == PaymentMethod.bankWallet)
        .fold(0.0, (sum, o) => sum + o.codAmount);
  }

  List<DriverDailyFinancialSummary> getDriverCollectionsForDate(DateTime date) {
    final dayDeliveredOrders = getDeliveredOrdersForDate(date);
    final Map<String, List<OrderEntity>> driverGroups = {};

    for (final order in dayDeliveredOrders) {
      final driverId = order.assignedDriverId ?? 'unassigned';
      driverGroups.putIfAbsent(driverId, () => []).add(order);
    }

    final List<DriverDailyFinancialSummary> summaries = [];
    driverGroups.forEach((driverId, orders) {
      final driverName = orders.first.assignedDriverName ?? 'سائق غير محدد';
      final cash = orders
          .where((o) => o.paymentMethod == PaymentMethod.cash || o.paymentMethod == null)
          .fold(0.0, (sum, o) => sum + o.codAmount);
      final digital = orders
          .where((o) => o.isPaidDigitally)
          .fold(0.0, (sum, o) => sum + o.codAmount);

      summaries.add(DriverDailyFinancialSummary(
        driverId: driverId,
        driverName: driverName,
        completedOrdersCount: orders.length,
        totalCashCollected: cash,
        totalDigitalCollected: digital,
        totalCollected: cash + digital,
        orders: orders,
      ));
    });

    summaries.sort((a, b) => b.totalCollected.compareTo(a.totalCollected));
    return summaries;
  }

  List<String> get availableZones {
    final zones = _orders.map((o) => o.zone).toSet().toList();
    zones.sort();
    return ['All', ...zones];
  }

  List<OrderEntity> getActiveOrdersForDriver(String driverId) {
    return _orders.where((o) => o.assignedDriverId == driverId && o.isActive).toList();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setStatusFilter(OrderStatus? status) {
    _selectedStatusFilter = status;
    notifyListeners();
  }

  void setZoneFilter(String? zone) {
    _selectedZoneFilter = zone;
    notifyListeners();
  }

  void setSortBy(OrderSortBy sortBy) {
    _sortBy = sortBy;
    notifyListeners();
  }

  Future<void> loadOrders() async {
    _isLoading = true;
    notifyListeners();

    final result = await orderRepository.getOrders();
    result.fold(
      onSuccess: (data) {
        _orders = List<OrderEntity>.from(data);
        _errorMessage = null;
      },
      onError: (failure) {
        _errorMessage = failure.message;
      },
    );

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> createOrder(OrderModel order) async {
    _isLoading = true;
    notifyListeners();

    final result = await orderRepository.createOrder(order);
    bool success = false;
    result.fold(
      onSuccess: (created) {
        _orders.insert(0, created);
        _errorMessage = null;
        success = true;

        if (created.assignedDriverId != null && sl.isRegistered<NotificationProvider>()) {
          sl<NotificationProvider>().notifyDriverOrderAssigned(
            driverId: created.assignedDriverId!,
            order: created,
          );
        }

        // Broadcast to cloud for real-time cross-device sync
        if (sl.isRegistered<LiveLocationSyncService>()) {
          sl<LiveLocationSyncService>().broadcastOrderCreated(created);
        }
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
      },
    );

    _isLoading = false;
    notifyListeners();
    return success;
  }

  Future<bool> updateOrderStatus(
    String orderId,
    OrderStatus status, {
    String? failureReason,
    PaymentMethod? paymentMethod,
    String? podReceiptUrl,
    String? driverNotes,
  }) async {
    final result = await orderRepository.updateOrderStatus(
      orderId,
      status,
      failureReason: failureReason,
      paymentMethod: paymentMethod,
      podReceiptUrl: podReceiptUrl,
      driverNotes: driverNotes,
    );
    bool success = false;
    result.fold(
      onSuccess: (updated) {
        final index = _orders.indexWhere((o) => o.id == updated.id);
        if (index != -1) {
          _orders[index] = updated;
        }
        success = true;

        // Notify Admin if order was delivered by driver
        if (status == OrderStatus.delivered && sl.isRegistered<NotificationProvider>()) {
          sl<NotificationProvider>().notifyAdminOrderDelivered(
            driverName: updated.assignedDriverName ?? 'السائق المسؤول',
            order: updated,
          );
        }

        // Broadcast to cloud for real-time cross-device sync
        if (sl.isRegistered<LiveLocationSyncService>()) {
          sl<LiveLocationSyncService>().broadcastOrderStatusUpdated(
            orderId: orderId,
            status: status,
            paymentMethod: paymentMethod,
            podReceiptUrl: podReceiptUrl,
            driverNotes: driverNotes,
            failureReason: failureReason,
          );
        }

        notifyListeners();
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
        notifyListeners();
      },
    );
    return success;
  }

  Future<bool> assignOrder(String orderId, String driverId, String driverName) async {
    final result = await orderRepository.assignOrder(orderId, driverId, driverName);
    bool success = false;
    result.fold(
      onSuccess: (updated) {
        final index = _orders.indexWhere((o) => o.id == updated.id);
        if (index != -1) {
          _orders[index] = updated;
        }
        success = true;

        // Notify driver if assigned
        if (sl.isRegistered<NotificationProvider>() && updated.assignedDriverId != null) {
          sl<NotificationProvider>().notifyDriverOrderAssigned(
            driverId: updated.assignedDriverId!,
            order: updated,
          );
        }

        // Broadcast to cloud
        if (sl.isRegistered<LiveLocationSyncService>()) {
          sl<LiveLocationSyncService>().broadcastOrderAssigned(
            orderId: orderId,
            driverId: driverId,
            driverName: driverName,
          );
        }

        notifyListeners();
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
        notifyListeners();
      },
    );
    return success;
  }


  Future<bool> updateOrderDetails({
    required String orderId,
    required String customerName,
    required String customerPhone,
    required String deliveryAddress,
    required double destinationLat,
    required double destinationLng,
    double? codAmount,
    String? deliveryNotes,
    String? zone,
    String? assignedDriverId,
    String? assignedDriverName,
  }) async {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return false;

    final existing = _orders[index];
    final updatedModel = (existing is OrderModel
            ? existing
            : OrderModel(
                id: existing.id,
                trackingNumber: existing.trackingNumber,
                customerName: existing.customerName,
                customerPhone: existing.customerPhone,
                deliveryAddress: existing.deliveryAddress,
                deliveryNotes: existing.deliveryNotes,
                destinationLat: existing.destinationLat,
                destinationLng: existing.destinationLng,
                status: existing.status,
                assignedDriverId: existing.assignedDriverId,
                assignedDriverName: existing.assignedDriverName,
                createdAt: existing.createdAt,
                updatedAt: existing.updatedAt,
                assignedAt: existing.assignedAt,
                pickedUpAt: existing.pickedUpAt,
                deliveredAt: existing.deliveredAt,
                failureReason: existing.failureReason,
                packageDescription: existing.packageDescription,
                packageWeightKg: existing.packageWeightKg,
                codAmount: existing.codAmount,
                zone: existing.zone,
                deliverySequence: existing.deliverySequence,
              ))
        .copyWith(
      customerName: customerName,
      customerPhone: customerPhone,
      deliveryAddress: deliveryAddress,
      destinationLat: destinationLat,
      destinationLng: destinationLng,
      codAmount: codAmount,
      deliveryNotes: deliveryNotes,
      zone: zone,
      assignedDriverId: assignedDriverId ?? existing.assignedDriverId,
      assignedDriverName: assignedDriverName ?? existing.assignedDriverName,
      updatedAt: DateTime.now(),
    );

    final result = await orderRepository.updateOrder(updatedModel);
    bool success = false;
    result.fold(
      onSuccess: (updated) {
        _orders[index] = updated;
        success = true;

        final summaryParts = <String>[];
        if (customerPhone != existing.customerPhone) summaryParts.add('الهاتف: $customerPhone');
        if (deliveryAddress != existing.deliveryAddress) summaryParts.add('العنوان: $deliveryAddress');
        final summary = summaryParts.isNotEmpty ? summaryParts.join(' • ') : 'تحديث في تفاصيل الطلب والموقع';

        // Notify assigned driver about the updated customer/address details
        if (updated.assignedDriverId != null && sl.isRegistered<NotificationProvider>()) {
          sl<NotificationProvider>().notifyDriverOrderUpdated(
            driverId: updated.assignedDriverId!,
            order: updated,
            updateSummary: summary,
          );
        }

        // Broadcast to cloud for real-time cross-device sync
        if (sl.isRegistered<LiveLocationSyncService>()) {
          sl<LiveLocationSyncService>().broadcastOrderUpdated(updatedModel, summary);
        }

        notifyListeners();
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
        notifyListeners();
      },
    );
    return success;
  }

  Future<bool> reorderDriverOrders(String driverId, List<String> orderedOrderIds) async {
    final result = await orderRepository.reorderDriverOrders(driverId, orderedOrderIds);
    bool success = false;
    result.fold(
      onSuccess: (_) {
        for (int i = 0; i < orderedOrderIds.length; i++) {
          final id = orderedOrderIds[i];
          final index = _orders.indexWhere((o) => o.id == id);
          if (index != -1) {
            final item = _orders[index];
            if (item is OrderModel) {
              _orders[index] = item.copyWith(deliverySequence: i + 1);
            }
          }
        }
        success = true;
        notifyListeners();
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
        notifyListeners();
      },
    );
    return success;
  }

  Future<bool> reassignAllOrders({
    required String fromDriverId,
    required String toDriverId,
    required String toDriverName,
  }) async {
    final result = await orderRepository.reassignAllOrders(
      fromDriverId: fromDriverId,
      toDriverId: toDriverId,
      toDriverName: toDriverName,
    );
    bool success = false;
    result.fold(
      onSuccess: (_) {
        final now = DateTime.now();
        for (int i = 0; i < _orders.length; i++) {
          if (_orders[i].assignedDriverId == fromDriverId && _orders[i].isActive) {
            _orders[i] = (_orders[i] as OrderModel).copyWith(
              assignedDriverId: toDriverId,
              assignedDriverName: toDriverName,
              updatedAt: now,
            );
          }
        }
        success = true;
        notifyListeners();
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
        notifyListeners();
      },
    );
    return success;
  }

  Future<bool> batchAssignOrders(
    Map<String, ({String driverId, String driverName})> assignments,
  ) async {
    final result = await orderRepository.batchAssignOrders(assignments);
    bool success = false;
    result.fold(
      onSuccess: (_) {
        final now = DateTime.now();
        for (final entry in assignments.entries) {
          final index = _orders.indexWhere((o) => o.id == entry.key);
          if (index != -1) {
            _orders[index] = (_orders[index] as OrderModel).copyWith(
              assignedDriverId: entry.value.driverId,
              assignedDriverName: entry.value.driverName,
              status: OrderStatus.assigned,
              assignedAt: now,
              updatedAt: now,
            );
          }
        }
        success = true;
        notifyListeners();
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
        notifyListeners();
      },
    );
    return success;
  }

  // ---------------------------------------------------------------------------
  // CLOUD DATA SYNC RECEIVER METHODS
  // ---------------------------------------------------------------------------

  void applyCloudOrderCreate(OrderModel created) {
    try {
      _orders = List<OrderEntity>.from(_orders);
      final index = _orders.indexWhere((o) => o.id == created.id);
      if (index == -1) {
        _orders.insert(0, created);
      } else {
        _orders[index] = created;
      }
      // Also save in local repository
      orderRepository.createOrder(created);

      if (created.assignedDriverId != null && sl.isRegistered<NotificationProvider>()) {
        sl<NotificationProvider>().notifyDriverOrderAssigned(
          driverId: created.assignedDriverId!,
          order: created,
        );
      }
      notifyListeners();
    } catch (e) {
      debugPrint('⚠️ Error in applyCloudOrderCreate: $e');
    }
  }

  void applyCloudOrderUpdate(OrderModel updated, String summary) {
    try {
      _orders = List<OrderEntity>.from(_orders);
      final index = _orders.indexWhere((o) => o.id == updated.id);
      if (index != -1) {
        _orders[index] = updated;
      } else {
        _orders.insert(0, updated);
      }
      // Also save in local repository
      orderRepository.updateOrder(updated);

      if (updated.assignedDriverId != null && sl.isRegistered<NotificationProvider>()) {
        sl<NotificationProvider>().notifyDriverOrderUpdated(
          driverId: updated.assignedDriverId!,
          order: updated,
          updateSummary: summary,
        );
      }
      notifyListeners();
    } catch (e) {
      debugPrint('⚠️ Error in applyCloudOrderUpdate: $e');
    }
  }

  void applyCloudOrderStatusUpdate(
    String orderId,
    OrderStatus status,
    PaymentMethod? paymentMethod,
    String? podReceiptUrl,
    String? driverNotes,
    String? failureReason,
  ) {
    try {
      _orders = List<OrderEntity>.from(_orders);
      final index = _orders.indexWhere((o) => o.id == orderId);
      if (index != -1) {
        final existing = _orders[index];
        final now = DateTime.now();
        final updated = (existing is OrderModel
                ? existing
                : OrderModel(
                    id: existing.id,
                    trackingNumber: existing.trackingNumber,
                    customerName: existing.customerName,
                    customerPhone: existing.customerPhone,
                    deliveryAddress: existing.deliveryAddress,
                    deliveryNotes: existing.deliveryNotes,
                    destinationLat: existing.destinationLat,
                    destinationLng: existing.destinationLng,
                    status: existing.status,
                    assignedDriverId: existing.assignedDriverId,
                    assignedDriverName: existing.assignedDriverName,
                    createdAt: existing.createdAt,
                    updatedAt: existing.updatedAt,
                    assignedAt: existing.assignedAt,
                    pickedUpAt: existing.pickedUpAt,
                    deliveredAt: existing.deliveredAt,
                    failureReason: existing.failureReason,
                    packageDescription: existing.packageDescription,
                    packageWeightKg: existing.packageWeightKg,
                    codAmount: existing.codAmount,
                    zone: existing.zone,
                    deliverySequence: existing.deliverySequence,
                  ))
            .copyWith(
          status: status,
          paymentMethod: paymentMethod ?? existing.paymentMethod,
          podReceiptUrl: podReceiptUrl ?? existing.podReceiptUrl,
          driverNotes: driverNotes ?? existing.driverNotes,
          failureReason: failureReason ?? existing.failureReason,
          updatedAt: now,
          deliveredAt: status == OrderStatus.delivered ? (existing.deliveredAt ?? now) : existing.deliveredAt,
          pickedUpAt: status == OrderStatus.pickedUp ? (existing.pickedUpAt ?? now) : existing.pickedUpAt,
        );

        _orders[index] = updated;
        orderRepository.updateOrderStatus(
          orderId,
          status,
          paymentMethod: paymentMethod,
          podReceiptUrl: podReceiptUrl,
          driverNotes: driverNotes,
          failureReason: failureReason,
        );

        if (status == OrderStatus.delivered && sl.isRegistered<NotificationProvider>()) {
          sl<NotificationProvider>().notifyAdminOrderDelivered(
            driverName: existing.assignedDriverName ?? 'السائق المسؤول',
            order: updated,
          );
        }
        notifyListeners();
      }
    } catch (e) {
      debugPrint('⚠️ Error in applyCloudOrderStatusUpdate: $e');
    }
  }

  void applyCloudOrderAssigned(String orderId, String driverId, String driverName, bool isHub) {
    try {
      _orders = List<OrderEntity>.from(_orders);
      final index = _orders.indexWhere((o) => o.id == orderId);
      if (index != -1) {
        final existing = _orders[index];
        if (existing is OrderModel) {
          final updated = existing.copyWith(
            assignedDriverId: driverId,
            assignedDriverName: driverName,
            status: OrderStatus.assigned,
            assignedAt: DateTime.now(),
            updatedAt: DateTime.now(),
          );
          _orders[index] = updated;
          orderRepository.assignOrder(orderId, driverId, driverName);

          if (sl.isRegistered<NotificationProvider>()) {
            sl<NotificationProvider>().notifyDriverOrderAssigned(
              driverId: driverId,
              order: updated,
              isMidShiftHubPickup: isHub,
            );
          }
        }
        notifyListeners();
      }
    } catch (e) {
      debugPrint('⚠️ Error in applyCloudOrderAssigned: $e');
    }
  }
}

class DriverDailyFinancialSummary {
  final String driverId;
  final String driverName;
  final int completedOrdersCount;
  final double totalCashCollected;
  final double totalDigitalCollected;
  final double totalCollected;
  final List<OrderEntity> orders;

  const DriverDailyFinancialSummary({
    required this.driverId,
    required this.driverName,
    required this.completedOrdersCount,
    required this.totalCashCollected,
    required this.totalDigitalCollected,
    required this.totalCollected,
    required this.orders,
  });
}
