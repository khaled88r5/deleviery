import '../../../../core/di/injection_container.dart';
import '../../../../core/services/driver_location_service.dart';
import '../../../drivers/presentation/providers/driver_provider.dart';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../drivers/presentation/screens/drivers_list_screen.dart';
import '../../../notifications/presentation/widgets/notification_bell_button.dart';
import '../../../orders/presentation/providers/order_provider.dart';
import '../../../orders/presentation/screens/orders_list_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_map_screen.dart';

class AdminMainScaffold extends StatefulWidget {
  const AdminMainScaffold({super.key});

  @override
  State<AdminMainScaffold> createState() => _AdminMainScaffoldState();
}

class _AdminMainScaffoldState extends State<AdminMainScaffold> {
  int _currentIndex = 0;

  void _onSelectTab(int index) {
    setState(() => _currentIndex = index);
  }

  void _confirmLogout(BuildContext context, AuthProvider auth) {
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
            'هل أنت متأكد من رغبتك في تسجيل الخروج من لوحة الإدارة؟',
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
              onPressed: () {
                Navigator.of(ctx).pop();
                auth.logout();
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

  DriverProvider? _liveDrivers;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !sl.isRegistered<DriverLocationService>()) return;
      _liveDrivers = context.read<DriverProvider>()
        ..startLiveFeed(sl<DriverLocationService>());
    });
  }

  @override
  void dispose() {
    _liveDrivers?.stopLiveFeed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final orderProvider = context.watch<OrderProvider>();
    final totalOrdersCount = orderProvider.orders.length;

    final screens = [
      AdminDashboardScreen(
        onNavigateToOrders: () => _onSelectTab(1),
        onNavigateToDrivers: () => _onSelectTab(2),
        onNavigateToMap: () => _onSelectTab(3),
      ),
      const OrdersListScreen(),
      const DriversListScreen(),
      const AdminMapScreen(),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: ResponsiveLayout(
          // Desktop & Tablet Navigation Rail (Right side in RTL)
          desktop: Row(
            children: [
              Container(
                width: 250,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  border: Border(
                    left: BorderSide(
                      color: AppColors.surfaceBorder,
                      width: 0.8,
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    // Brand Header
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: AppColors.surfaceBorder,
                            width: 0.8,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.local_shipping_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'مسار',
                                style: GoogleFonts.cairo(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'لوحة عمليات الإدارة',
                                style: GoogleFonts.ibmPlexSansArabic(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Nav links
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 16,
                        ),
                        children: [
                          _buildRailNavItem(
                            index: 0,
                            icon: Icons.dashboard_rounded,
                            label: 'لوحة التحكم',
                          ),
                          const SizedBox(height: 4),
                          _buildRailNavItem(
                            index: 1,
                            icon: Icons.inventory_2_rounded,
                            label: 'الطلبات',
                            badgeText: totalOrdersCount.toString(),
                          ),
                          const SizedBox(height: 4),
                          _buildRailNavItem(
                            index: 2,
                            icon: Icons.two_wheeler_rounded,
                            label: 'الأسطول والسائقين',
                          ),
                          const SizedBox(height: 4),
                          _buildRailNavItem(
                            index: 3,
                            icon: Icons.map_rounded,
                            label: 'الخريطة المباشرة',
                          ),
                          const SizedBox(height: 12),
                          const Divider(
                            color: AppColors.surfaceBorder,
                            height: 1,
                          ),
                          const SizedBox(height: 12),
                          // Notifications item
                          ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            leading: const Icon(
                              Icons.notifications_rounded,
                              size: 20,
                              color: AppColors.textSecondary,
                            ),
                            title: Text(
                              'الإشعارات',
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            trailing: const NotificationBellButton(
                              isAdmin: true,
                            ),
                            onTap: () {},
                          ),
                          // Logout item
                          ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            leading: const Icon(
                              Icons.logout_rounded,
                              size: 20,
                              color: AppColors.error,
                            ),
                            title: Text(
                              'تسجيل الخروج',
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.error,
                              ),
                            ),
                            onTap: () => _confirmLogout(context, auth),
                          ),
                        ],
                      ),
                    ),

                    // Bottom profile chip
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: AppColors.surfaceBorder,
                            width: 0.8,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: AppColors.primary,
                            child: Text(
                              auth.currentUser?.name.isNotEmpty == true
                                  ? auth.currentUser!.name.substring(0, 1)
                                  : 'م',
                              style: GoogleFonts.cairo(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  auth.currentUser?.name ?? 'سارة Jenkins',
                                  style: GoogleFonts.ibmPlexSansArabic(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'مشرف العمليات الرئيسي',
                                  style: GoogleFonts.ibmPlexSansArabic(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: screens[_currentIndex]),
            ],
          ),
          mobile: screens[_currentIndex],
        ),
        bottomNavigationBar: ResponsiveLayout.isDesktop(context)
            ? null
            : Container(
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  border: Border(
                    top: BorderSide(color: AppColors.surfaceBorder, width: 0.8),
                  ),
                ),
                child: BottomNavigationBar(
                  currentIndex: _currentIndex,
                  onTap: _onSelectTab,
                  type: BottomNavigationBarType.fixed,
                  backgroundColor: AppColors.surfaceContainerLowest,
                  selectedItemColor: AppColors.primary,
                  unselectedItemColor: AppColors.textSecondary,
                  selectedLabelStyle: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                  unselectedLabelStyle: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                  items: [
                    const BottomNavigationBarItem(
                      icon: Icon(Icons.dashboard_outlined),
                      activeIcon: Icon(Icons.dashboard_rounded),
                      label: 'التحكم',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.inventory_2_outlined),
                      activeIcon: const Icon(Icons.inventory_2_rounded),
                      label: 'الطلبات ($totalOrdersCount)',
                    ),
                    const BottomNavigationBarItem(
                      icon: Icon(Icons.two_wheeler_outlined),
                      activeIcon: Icon(Icons.two_wheeler_rounded),
                      label: 'الأسطول',
                    ),
                    const BottomNavigationBarItem(
                      icon: Icon(Icons.map_outlined),
                      activeIcon: Icon(Icons.map_rounded),
                      label: 'الخريطة',
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildRailNavItem({
    required int index,
    required IconData icon,
    required String label,
    String? badgeText,
  }) {
    final isSelected = _currentIndex == index;
    return Material(
      color: isSelected ? AppColors.secondaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: () => _onSelectTab(index),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              if (badgeText != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badgeText,
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? Colors.white
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
