import '../../../../core/network/api_result.dart';
import '../../domain/entities/order_entity.dart';
import '../../data/models/order_model.dart';

abstract class OrderRepository {
  Stream<List<OrderEntity>>? get ordersStream => null;
  Future<ApiResult<List<OrderEntity>>> getOrders();
  Future<ApiResult<OrderEntity>> getOrderById(String id);
  Future<ApiResult<List<OrderEntity>>> getOrdersByDriverId(String driverId);
  Future<ApiResult<OrderEntity>> createOrder(OrderModel order);
  Future<ApiResult<OrderEntity>> updateOrder(OrderModel order);
  Future<ApiResult<OrderEntity>> updateOrderStatus(
    String orderId,
    OrderStatus status, {
    String? failureReason,
    PaymentMethod? paymentMethod,
    String? podReceiptUrl,
    String? driverNotes,
  });
  Future<ApiResult<OrderEntity>> assignOrder(
    String orderId,
    String driverId,
    String driverName,
  );
  Future<ApiResult<void>> reassignAllOrders({
    required String fromDriverId,
    required String toDriverId,
    required String toDriverName,
  });
  Future<ApiResult<void>> batchAssignOrders(
    Map<String, ({String driverId, String driverName})> assignments,
  );
  Future<ApiResult<void>> reorderDriverOrders(
    String driverId,
    List<String> orderedOrderIds,
  );
  Future<ApiResult<void>> deleteOrder(String id);
}
