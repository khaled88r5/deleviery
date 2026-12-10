import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../drivers/presentation/providers/driver_provider.dart';
import '../../../notifications/presentation/widgets/notification_bell_button.dart';
import '../providers/driver_shift_provider.dart';
import 'driver_dashboard_screen.dart';
import 'driver_map_view.dart';
import 'driver_orders_screen.dart';

class DriverMainScaffold extends StatefulWidget {
  const DriverMainScaffold({super.key});

  @override
  State<DriverMainScaffold> createState() => _DriverMainScaffoldState();
}

class _DriverMainScaffoldState extends State<DriverMainScaffold> {
  int _currentIndex = 0;
  String? _initializedDriverId;

  void _onSelectTab(int index) {
    setState(() => _currentIndex = index);
  }

  void _confirmLogout(
    BuildContext context,
    AuthProvider auth,
    DriverShiftProvider shift,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(
            'تسجيل الخروج',
            style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
          ),
          content: Text(
            shift.isOnShift
                ? 'تنبيه: أنت في شيفت نشط حالياً. هل تريد إنهاء الشيفت وتسجيل الخروج؟'
                : 'هل أنت متأكد من رغبتك في تسجيل الخروج من تطبيق السائق؟',
            style: GoogleFonts.ibmPlexSansArabic(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'إلغاء',
                style: GoogleFonts.ibmPlexSansArabic(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () async {
                Navigator.of(ctx).pop();
                if (shift.isOnShift) {
                  final ended = await shift.endShift();
                  if (!mounted) return;
                  if (!ended) {
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'لم يتم إنهاء الشيفت. تحقق من الاتصال وحاول تاني.',
                        ),
                      ),
                    );
                    return;
                  }
                }
                shift.reset();
                _initializedDriverId = null;
                await auth.logout();
              },
              child: Text(
                'تأكيد الخروج',
                style: GoogleFonts.cairo(
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final driverProvider = context.watch<DriverProvider>();
    final shift = context.watch<DriverShiftProvider>();

    final user = auth.currentUser;
    final driverId = user?.driverId ?? 'DRV-101';
    final currentDriver = driverProvider.getDriverById(driverId);

    // Initialize shift provider if driver changed or not yet initialized
    if (currentDriver != null && _initializedDriverId != currentDriver.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _initializedDriverId == currentDriver.id) return;
        shift.initializeForDriver(currentDriver);
        _initializedDriverId = currentDriver.id;
      });
    }

    final screens = [
      DriverDashboardScreen(
        onNavigateToOrders: () => _onSelectTab(1),
        onNavigateToMap: () => _onSelectTab(2),
      ),
      const DriverOrdersScreen(),
      const DriverMapView(),
    ];

    final driverName = currentDriver?.name ?? user?.name ?? 'سائق مسار';
    final firstLetter = driverName.isNotEmpty
        ? driverName.substring(0, 1)
        : 'س';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              border: Border(
                bottom: BorderSide(color: AppColors.surfaceBorder, width: 0.8),
              ),
            ),
            child: SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          firstLetter,
                          style: GoogleFonts.cairo(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                driverName,
                                style: GoogleFonts.cairo(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: shift.isOnShift
                                      ? AppColors.successContainer
                                      : AppColors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  shift.isOnShift ? 'في الشيفت' : 'خارج الشيفت',
                                  style: GoogleFonts.ibmPlexSansArabic(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: shift.isOnShift
                                        ? AppColors.onSuccessContainer
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Icon(
                                Icons.gps_fixed_rounded,
                                size: 12,
                                color: shift.isOnShift
                                    ? AppColors.success
                                    : AppColors.textMuted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                shift.isOnShift
                                    ? 'تتبع GPS نشط (دقة عالية)'
                                    : 'تتبع الموقع متوقف',
                                style: GoogleFonts.ibmPlexSansArabic(
                                  fontSize: 10,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      NotificationBellButton(
                        isAdmin: false,
                        driverId: currentDriver?.id,
                        iconColor: AppColors.textPrimary,
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'تسجيل الخروج',
                        icon: const Icon(
                          Icons.logout_rounded,
                          color: AppColors.error,
                          size: 20,
                        ),
                        onPressed: () => _confirmLogout(context, auth, shift),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: screens[_currentIndex],
          ),
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            border: Border(
              top: BorderSide(color: AppColors.surfaceBorder, width: 0.8),
            ),
          ),
          child: SafeArea(
            child: SizedBox(
              height: 60,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildBottomTab(
                    index: 0,
                    icon: Icons.home_rounded,
                    label: 'الرئيسية / الشيفت',
                  ),
                  _buildBottomTab(
                    index: 1,
                    icon: Icons.inventory_2_rounded,
                    label: 'الطلبات (${shift.myActiveOrders.length})',
                  ),
                  _buildBottomTab(
                    index: 2,
                    icon: Icons.map_rounded,
                    label: 'الخريطة والمسار',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomTab({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;
    return InkWell(
      onTap: () => _onSelectTab(index),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: isSelected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.ibmPlexSansArabic(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
