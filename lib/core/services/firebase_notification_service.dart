import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../di/injection_container.dart';
import '../../features/notifications/domain/entities/app_notification_entity.dart';
import '../../features/notifications/presentation/providers/notification_provider.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('FCM Background message handling: ${message.messageId}');
}

class FirebaseNotificationService {
  static String? _fcmToken;
  static bool _isInitialized = false;

  static String? get fcmToken => _fcmToken;
  static bool get isInitialized => _isInitialized;

  static Future<void> initialize() async {
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;

      // 1. Request notification permissions from device
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      debugPrint('FCM Authorization status: ${settings.authorizationStatus}');

      // 2. Fetch device registration token (APNs on iOS / FCM on Android)
      _fcmToken = await messaging.getToken();
      debugPrint('=============================================');
      debugPrint('🔥 FCM DEVICE TOKEN: $_fcmToken');
      debugPrint('=============================================');

      messaging.onTokenRefresh.listen((token) {
        _fcmToken = token;
        debugPrint('🔥 FCM Token refreshed: $token');
      });

      // 3. Handle Foreground messages
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint('FCM onMessage received in foreground: ${message.notification?.title}');

        final title = message.notification?.title ?? 'إشعار جديد من مركز التوزيع';
        final body = message.notification?.body ?? '';

        if (sl.isRegistered<NotificationProvider>()) {
          sl<NotificationProvider>().addNotification(
            AppNotificationEntity(
              id: message.messageId ?? DateTime.now().millisecondsSinceEpoch.toString(),
              title: title,
              message: body,
              timestamp: DateTime.now(),
              targetRole: NotificationRole.all,
              type: NotificationType.generalAlert,
            ),
          );
        }
      });

      // 4. Handle Notification click when opening the app
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        debugPrint('FCM onMessageOpenedApp clicked: ${message.data}');
      });

      _isInitialized = true;
    } catch (e) {
      debugPrint('Firebase Notification Service initialization note: $e');
    }
  }

  /// Triggers a test in-app notification to verify notification sounds & counters
  static void triggerTestNotification({required String title, required String body}) {
    if (sl.isRegistered<NotificationProvider>()) {
      sl<NotificationProvider>().addNotification(
        AppNotificationEntity(
          id: 'TEST-${DateTime.now().millisecondsSinceEpoch}',
          title: title,
          message: body,
          timestamp: DateTime.now(),
          targetRole: NotificationRole.all,
          type: NotificationType.generalAlert,
        ),
      );
    }
  }
}
