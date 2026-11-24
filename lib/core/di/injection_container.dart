import 'package:get_it/get_it.dart';
import '../services/live_location_sync_service.dart';
import '../services/location_service.dart';
import '../services/mid_shift_pickup_service.dart';
import '../services/route_optimization_service.dart';
import '../services/routing_service.dart';
import '../services/shift_history_service.dart';
import '../services/smart_distribution_service.dart';
import '../services/stationary_detection_service.dart';
import '../services/whatsapp_notification_service.dart';
import '../../features/admin/domain/repositories/distribution_hub_repository.dart';
import '../../features/admin/data/repositories/mock_distribution_hub_repository.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/data/repositories/firebase_auth_repository.dart';
import '../../features/drivers/domain/repositories/driver_repository.dart';
import '../../features/drivers/data/repositories/firestore_driver_repository.dart';
import '../../features/drivers/domain/repositories/service_area_repository.dart';
import '../../features/drivers/data/repositories/mock_service_area_repository.dart';
import '../../features/notifications/presentation/providers/notification_provider.dart';
import '../../features/orders/domain/repositories/order_repository.dart';
import '../../features/orders/data/repositories/firestore_order_repository.dart';

final sl = GetIt.instance;

Future<void> initDependencyInjection() async {
  // Services & Global Providers
  sl.registerLazySingleton<NotificationProvider>(() => NotificationProvider());
  sl.registerLazySingleton<LocationService>(() => GeolocatorLocationService());
  sl.registerLazySingleton<RoutingService>(() => OsrmRoutingService());
  sl.registerLazySingleton<WhatsAppNotificationService>(
    () => WhatsAppNotificationService(routingService: sl<RoutingService>()),
  );
  sl.registerLazySingleton<SmartDistributionService>(() => SmartDistributionService());
  sl.registerLazySingleton<StationaryDetectionService>(() => StationaryDetectionService());
  sl.registerLazySingleton<RouteOptimizationService>(
    () => RouteOptimizationService(routingService: sl<RoutingService>()),
  );
  sl.registerLazySingleton<MidShiftPickupService>(
    () => MidShiftPickupService(routingService: sl<RoutingService>()),
  );
  sl.registerLazySingleton<ShiftHistoryService>(() => ShiftHistoryService());
  sl.registerLazySingleton<LiveLocationSyncService>(() => LiveLocationSyncService());

  // Repositories (Cloud Firestore & Firebase Auth Backend)
  sl.registerLazySingleton<AuthRepository>(() => FirebaseAuthRepository());
  sl.registerLazySingleton<DriverRepository>(() => FirestoreDriverRepository());
  sl.registerLazySingleton<OrderRepository>(() => FirestoreOrderRepository());
  sl.registerLazySingleton<ServiceAreaRepository>(() => MockServiceAreaRepository());
  sl.registerLazySingleton<DistributionHubRepository>(() => MockDistributionHubRepository());
}
