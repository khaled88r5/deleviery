import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../orders/presentation/screens/order_detail_screen.dart';
import '../../domain/entities/app_notification_entity.dart';
import '../providers/notification_provider.dart';

class NotificationsSheet extends StatelessWidget {
  final bool isAdmin;
  final String? driverId;

  const NotificationsSheet({super.key, required this.isAdmin, this.driverId});

  static Future<void> show(
    BuildContext context, {
    required bool isAdmin,
    String? driverId,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          NotificationsSheet(isAdmin: isAdmin, driverId: driverId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notifProvider = context.watch<NotificationProvider>();
    final items = isAdmin
        ? notifProvider.getNotificationsForAdmin()
        : notifProvider.getNotificationsForDriver(driverId ?? '');

    final unreadCount = isAdmin
        ? notifProvider.unreadCountForAdmin
        : notifProvider.unreadCountForDriver(driverId ?? '');

    final timeFormatter = DateFormat('hh:mm a • dd/MM');

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.only(top: 16, left: 20, right: 20, bottom: 24),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.80,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.surfaceBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.notifications_active_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'الإشعارات (${items.length})',
                    style: AppTypography.titleLarge.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (unreadCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$unreadCount جديد',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (unreadCount > 0)
                TextButton(
                  onPressed: () {
                    if (isAdmin) {
                      notifProvider.markAllAsReadForAdmin();
                    } else if (driverId != null) {
                      notifProvider.markAllAsReadForDriver(driverId!);
                    }
                  },
                  child: const Text(
                    'تحديد الكل كمقروء',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          Expanded(
            child: notifProvider.error != null
                ? Center(child: Text(notifProvider.error!))
                : notifProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.notifications_off_outlined,
                          size: 48,
                          color: AppColors.textMuted,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'لا توجد إشعارات جديدة حالياً',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 4,
                        ),
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _getBgColor(item.type),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _getIcon(item.type),
                            color: _getIconColor(item.type),
                            size: 20,
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                style: TextStyle(
                                  fontWeight: item.isRead
                                      ? FontWeight.w600
                                      : FontWeight.w800,
                                  fontSize: 14,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (!item.isRead)
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              item.message,
                              style: TextStyle(
                                fontSize: 12,
                                color: item.isRead
                                    ? AppColors.textSecondary
                                    : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              timeFormatter.format(item.timestamp),
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                        onTap: () {
                          notifProvider.markAsRead(item.id);
                          if (item.orderId != null && isAdmin) {
                            Navigator.of(context).pop();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    OrderDetailScreen(orderId: item.orderId!),
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Color _getBgColor(NotificationType type) {
    switch (type) {
      case NotificationType.orderDeliveredByDriver:
        return const Color(0xFFDCFCE7);
      case NotificationType.orderUpdatedByAdmin:
        return const Color(0xFFFEF3C7);
      case NotificationType.orderAssigned:
        return AppColors.primarySoft;
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  Color _getIconColor(NotificationType type) {
    switch (type) {
      case NotificationType.orderDeliveredByDriver:
        return const Color(0xFF16A34A);
      case NotificationType.orderUpdatedByAdmin:
        return const Color(0xFFD97706);
      case NotificationType.orderAssigned:
        return AppColors.primary;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getIcon(NotificationType type) {
    switch (type) {
      case NotificationType.orderDeliveredByDriver:
        return Icons.check_circle_rounded;
      case NotificationType.orderUpdatedByAdmin:
        return Icons.edit_notifications_rounded;
      case NotificationType.orderAssigned:
        return Icons.assignment_ind_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }
}
