import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../providers/notification_provider.dart';
import 'notifications_sheet.dart';

class NotificationBellButton extends StatelessWidget {
  final bool isAdmin;
  final String? driverId;
  final Color? iconColor;

  const NotificationBellButton({
    super.key,
    required this.isAdmin,
    this.driverId,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final notifProvider = context.watch<NotificationProvider>();
    final unreadCount = isAdmin
        ? notifProvider.unreadCountForAdmin
        : notifProvider.unreadCountForDriver(driverId ?? '');

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'الإشعارات',
          icon: Icon(
            unreadCount > 0 ? Icons.notifications_active_rounded : Icons.notifications_outlined,
            color: iconColor ?? AppColors.primary,
          ),
          onPressed: () {
            NotificationsSheet.show(
              context,
              isAdmin: isAdmin,
              driverId: driverId,
            );
          },
        ),
        if (unreadCount > 0)
          Positioned(
            top: 6,
            right: 6,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Color(0xFFEF4444),
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              alignment: Alignment.center,
              child: Text(
                unreadCount > 9 ? '9+' : '$unreadCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  height: 1,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
