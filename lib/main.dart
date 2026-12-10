import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';

import 'core/services/firebase_notification_service.dart';
import 'firebase_options.dart';

import 'core/di/injection_container.dart';
import 'core/services/location_service.dart';
import 'core/services/shift_history_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/admin/presentation/screens/admin_main_scaffold.dart';
import 'features/driver/presentation/providers/driver_shift_provider.dart';
import 'features/driver/presentation/screens/driver_main_scaffold.dart';
import 'features/drivers/domain/repositories/driver_repository.dart';
import 'features/drivers/domain/repositories/service_area_repository.dart';
import 'features/drivers/presentation/providers/driver_provider.dart';
import 'features/drivers/presentation/providers/service_area_provider.dart';
import 'features/admin/domain/repositories/distribution_hub_repository.dart';
import 'features/admin/presentation/providers/distribution_hub_provider.dart';
import 'features/notifications/presentation/providers/notification_provider.dart';
import 'features/orders/domain/repositories/order_repository.dart';
import 'features/orders/presentation/providers/order_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Clean Architecture Dependency Injection container
  await initDependencyInjection();

  // Initialize Firebase (Connected to delivery-64492)
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseNotificationService.initialize();
  } catch (e) {
    debugPrint('Firebase initialization note: $e');
  }

  runApp(const DeliveryManagementApp());
}

class DeliveryManagementApp extends StatelessWidget {
  const DeliveryManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ShiftHistoryService>(
          create: (_) => sl<ShiftHistoryService>(),
        ),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(authRepository: sl<AuthRepository>()),
        ),
        ChangeNotifierProxyProvider<AuthProvider, NotificationProvider>(
          lazy: false,
          create: (_) => NotificationProvider(),
          update: (_, auth, provider) => provider!..bind(auth.currentUser),
        ),
        ChangeNotifierProvider<DriverProvider>(
          create: (_) =>
              DriverProvider(driverRepository: sl<DriverRepository>()),
        ),
        ChangeNotifierProvider<ServiceAreaProvider>(
          create: (_) => ServiceAreaProvider(
            serviceAreaRepository: sl<ServiceAreaRepository>(),
          ),
        ),
        ChangeNotifierProvider<DistributionHubProvider>(
          create: (_) => DistributionHubProvider(
            hubRepository: sl<DistributionHubRepository>(),
          ),
        ),
        ChangeNotifierProvider<OrderProvider>(
          create: (_) => OrderProvider(orderRepository: sl<OrderRepository>()),
        ),
        ChangeNotifierProxyProvider<OrderProvider, DriverShiftProvider>(
          create: (ctx) => DriverShiftProvider(
            locationService: sl<LocationService>(),
            driverRepository: sl<DriverRepository>(),
            orderProvider: ctx.read<OrderProvider>(),
          ),
          update: (ctx, orderProvider, shiftProvider) {
            final provider =
                shiftProvider ??
                DriverShiftProvider(
                  locationService: sl<LocationService>(),
                  driverRepository: sl<DriverRepository>(),
                  orderProvider: orderProvider,
                );
            provider.syncWithOrderProvider(orderProvider);
            return provider;
          },
        ),
      ],
      child: MaterialApp(
        title: 'Delivery Management System',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AppRootRouter(),
      ),
    );
  }
}

/// Dynamic root router that responds to authentication & active user role
class AppRootRouter extends StatelessWidget {
  const AppRootRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isLoading && auth.currentUser == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!auth.isLoggedIn) {
      return const LoginScreen();
    }

    final user = auth.currentUser!;
    if (user.isAdmin) {
      return const AdminMainScaffold();
    } else {
      return const DriverMainScaffold();
    }
  }
}
