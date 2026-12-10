import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Local device alerts for confirmed Firestore changes. No push sender or token.
class FirebaseNotificationService {
  static const channelId = 'dms_alerts';
  static const channelName = 'إشعارات التطبيق';
  static const channelDescription = 'إشعارات الطلبات والإسناد والتسليم';
  static final _local = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static Future<void>? _initialization;
  static int _notificationId =
      DateTime.now().millisecondsSinceEpoch % 1000000000;

  static Future<void> initialize() => _initialization ??= _initialize();

  static Future<void> _initialize() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    try {
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: true,
          ),
        ),
      );
      final android = _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          channelId,
          channelName,
          description: channelDescription,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );
      await android?.requestNotificationsPermission();
      _ready = true;
    } catch (e) {
      debugPrint('Could not initialize local notifications: $e');
    }
  }

  static Future<void> showLocal({
    required String title,
    required String body,
  }) async {
    await initialize();
    if (!_ready) return;
    try {
      await _local.show(
        id: ++_notificationId,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            icon: 'ic_notification',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
      );
    } catch (e) {
      debugPrint('Could not show local notification: $e');
    }
  }
}
