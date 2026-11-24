import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/user_entity.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  UserRole? _activeRoleView; // null = role selection, UserRole.admin, UserRole.driver
  final _adminEmailCtrl = TextEditingController(text: 'admin@deliveryhub.com');
  final _adminPassCtrl = TextEditingController(text: '123456');

  final _driverEmailCtrl = TextEditingController(text: 'ahmed.driver@deliveryhub.com');
  final _driverPassCtrl = TextEditingController(text: '123456');

  bool _adminPassVisible = false;
  bool _driverPassVisible = false;
  bool _rememberMe = true;
  bool _isLoading = false;
  String? _localError;

  @override
  void dispose() {
    _adminEmailCtrl.dispose();
    _adminPassCtrl.dispose();
    _driverEmailCtrl.dispose();
    _driverPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitLogin(UserRole role) async {
    final auth = context.read<AuthProvider>();
    setState(() {
      _isLoading = true;
      _localError = null;
    });

    final email = role == UserRole.admin ? _adminEmailCtrl.text.trim() : _driverEmailCtrl.text.trim();
    final pass = role == UserRole.admin ? _adminPassCtrl.text : _driverPassCtrl.text;

    final success = await auth.login(
      email: email,
      password: pass,
      role: role,
    );

    if (mounted) {
      setState(() {
        _isLoading = false;
        if (!success) {
          _localError = auth.errorMessage ?? 'بيانات الدخول غير صحيحة. يرجى التحقق وإعادة المحاولة.';
        }
      });
    }
  }

  void _quickSwitchDriver(String email) {
    setState(() {
      _driverEmailCtrl.text = email;
      _driverPassCtrl.text = '123456';
      _localError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 900;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: isWide
            ? Row(
                children: [
                  // Cobalt Operational Brand Panel (lg:w-5/12)
                  Expanded(
                    flex: 5,
                    child: _buildBrandedSidePanel(),
                  ),
                  // Form Workspace
                  Expanded(
                    flex: 7,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: _buildMainForm(),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : SafeArea(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _buildMobileHeader(),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: _buildMainForm(),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildBrandedSidePanel() {
    return Container(
      color: AppColors.primary,
      padding: const EdgeInsets.all(48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Logo & Name
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.onPrimaryContainer.withValues(alpha: 0.3),
                  ),
                ),
                child: const Icon(
                  Icons.local_shipping_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'مسار',
                    style: GoogleFonts.cairo(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'نظام إدارة التوصيل والعمليات اللوجستية',
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Central Pitch
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'إدارة متكاملة للأسطول والتحصيلات لحظة بلحظة',
                style: GoogleFonts.cairo(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'منصة تشغيلية موثوقة تفصل بين مركز التحكم الإداري وتطبيق المناديب الميداني، لمتابعة الشحنات، التوزيع الجغرافي الذكي، وتسوية الكاش والتحويلات الرقمية بدقة.',
                style: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  color: Colors.white.withValues(alpha: 0.88),
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '128+',
                            style: GoogleFonts.cairo(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'أوردر يومي مُدار بالكامل',
                            style: GoogleFonts.ibmPlexSansArabic(
                              fontSize: 12,
                              color: AppColors.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '4 مناطق',
                            style: GoogleFonts.cairo(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'تغطية حية بالقاهرة والجيزة',
                            style: GoogleFonts.ibmPlexSansArabic(
                              fontSize: 12,
                              color: AppColors.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Footer
          Text(
            'نظام مسار لإدارة التوصيل • بوابة دخول موحدة وآمنة حسب الصلاحية',
            style: GoogleFonts.ibmPlexSansArabic(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileHeader() {
    return Container(
      color: AppColors.primary,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.local_shipping_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Text(
                'مسار — Masar',
                style: GoogleFonts.cairo(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'نظام إدارة التوصيل والعمليات اللوجستية',
            style: GoogleFonts.ibmPlexSansArabic(
              fontSize: 13,
              color: AppColors.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainForm() {
    if (_activeRoleView == null) {
      return _buildRoleSelectionView();
    } else if (_activeRoleView == UserRole.admin) {
      return _buildAdminLoginView();
    } else {
      return _buildDriverLoginView();
    }
  }

  // --- Step 1: Role Selection Cards ---
  Widget _buildRoleSelectionView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'اختر بوابة الدخول',
          style: GoogleFonts.cairo(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'حدد دورك الوظيفي للانتقال إلى شاشة تسجيل الدخول المخصصة وتوجيهك تلقائياً.',
          style: GoogleFonts.ibmPlexSansArabic(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 24),

        // Admin Card
        _buildRoleInteractiveCard(
          icon: Icons.admin_panel_settings_rounded,
          iconBg: AppColors.secondaryContainer,
          iconColor: AppColors.onSecondaryContainer,
          title: 'مدير / مشرف العمليات',
          description: 'لوحة التحكم، التوزيع الجغرافي الذكي، متابعة الأسطول والتقارير المالية',
          onTap: () => setState(() => _activeRoleView = UserRole.admin),
        ),
        const SizedBox(height: 16),

        // Driver Card
        _buildRoleInteractiveCard(
          icon: Icons.two_wheeler_rounded,
          iconBg: AppColors.warningContainer,
          iconColor: AppColors.onWarningContainer,
          title: 'سائق التوصيل',
          description: 'تطبيق المندوب الميداني، إدارة الشيفت، خط السير اليومي وتحديث حالات التسليم',
          onTap: () => setState(() => _activeRoleView = UserRole.driver),
        ),
      ],
    );
  }

  Widget _buildRoleInteractiveCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String description,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.surfaceBorder, width: 1),
          boxShadow: AppColors.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.cairo(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: AppColors.primary),
          ],
        ),
      ),
    );
  }

  // --- Step 2A: Admin Login Form ---
  Widget _buildAdminLoginView() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.surfaceBorder, width: 1),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header & Back button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: () => setState(() => _activeRoleView = null),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.primary),
                label: Text(
                  'تغيير الدور',
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'بوابة مشرف العمليات',
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Text(
            'تسجيل دخول الإدارة',
            style: GoogleFonts.cairo(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'أدخل بيانات حساب المشرف للوصول إلى مركز العمليات.',
            style: GoogleFonts.ibmPlexSansArabic(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),

          // Error banner
          if (_localError != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _localError!,
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Form fields
          Text(
            'البريد الإلكتروني',
            style: GoogleFonts.ibmPlexSansArabic(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _adminEmailCtrl,
            decoration: const InputDecoration(
              hintText: 'admin@deliveryhub.com',
              prefixIcon: Icon(Icons.email_outlined, size: 20),
            ),
          ),
          const SizedBox(height: 16),

          Text(
            'كلمة المرور',
            style: GoogleFonts.ibmPlexSansArabic(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _adminPassCtrl,
            obscureText: !_adminPassVisible,
            decoration: InputDecoration(
              hintText: '••••••••',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
              suffixIcon: IconButton(
                icon: Icon(
                  _adminPassVisible ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                  size: 20,
                  color: AppColors.textMuted,
                ),
                onPressed: () => setState(() => _adminPassVisible = !_adminPassVisible),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Remember Me & Forgot Password
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Checkbox(
                    value: _rememberMe,
                    activeColor: AppColors.primary,
                    onChanged: (v) => setState(() => _rememberMe = v ?? true),
                  ),
                  Text(
                    'تذكرني على هذا الجهاز',
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              Text(
                'نسيت كلمة المرور؟',
                style: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Submit Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _isLoading ? null : () => _submitLogin(UserRole.admin),
              child: _isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      'دخول إلى لوحة العمليات',
                      style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Step 2B: Driver Login Form ---
  Widget _buildDriverLoginView() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.surfaceBorder, width: 1),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header & Back button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: () => setState(() => _activeRoleView = null),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.primary),
                label: Text(
                  'تغيير الدور',
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.warningContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'بوابة سائق التوصيل',
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onWarningContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Text(
            'تسجيل دخول السائق',
            style: GoogleFonts.cairo(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'أدخل حسابك المسجل لبدء الشيفت ومتابعة خط السير وتوصيل الشحنات.',
            style: GoogleFonts.ibmPlexSansArabic(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),

          // Active shift warning
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.warningContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'تنبيه: في حال وجود شيفت نشط على جهاز آخر، يرجى إنهاء الشيفت أو تسليم العهدة قبل تسجيل الخروج.',
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.onWarningContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Error banner
          if (_localError != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _localError!,
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Quick Driver Switch Chips
          Text(
            'اختر حساب السائق للتجربة السريعة:',
            style: GoogleFonts.ibmPlexSansArabic(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildQuickDriverChip('أحمد (DRV-101)', 'ahmed.driver@deliveryhub.com'),
                const SizedBox(width: 8),
                _buildQuickDriverChip('يوسف (DRV-102)', 'youssef.driver@deliveryhub.com'),
                const SizedBox(width: 8),
                _buildQuickDriverChip('عمر (DRV-104)', 'omar.driver@deliveryhub.com'),
                const SizedBox(width: 8),
                _buildQuickDriverChip('طارق (DRV-105)', 'tarek.driver@deliveryhub.com'),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Form fields
          Text(
            'البريد الإلكتروني / رقم الحساب',
            style: GoogleFonts.ibmPlexSansArabic(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _driverEmailCtrl,
            decoration: const InputDecoration(
              hintText: 'ahmed.driver@deliveryhub.com',
              prefixIcon: Icon(Icons.badge_outlined, size: 20),
            ),
          ),
          const SizedBox(height: 16),

          Text(
            'كلمة المرور',
            style: GoogleFonts.ibmPlexSansArabic(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _driverPassCtrl,
            obscureText: !_driverPassVisible,
            decoration: InputDecoration(
              hintText: '••••••••',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
              suffixIcon: IconButton(
                icon: Icon(
                  _driverPassVisible ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                  size: 20,
                  color: AppColors.textMuted,
                ),
                onPressed: () => setState(() => _driverPassVisible = !_driverPassVisible),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Remember Me & Help
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Checkbox(
                    value: _rememberMe,
                    activeColor: AppColors.primary,
                    onChanged: (v) => setState(() => _rememberMe = v ?? true),
                  ),
                  Text(
                    'تذكرني',
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              Text(
                'مساعدة؟',
                style: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Submit Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
              ),
              onPressed: _isLoading ? null : () => _submitLogin(UserRole.driver),
              child: _isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      'دخول وبدء الشيفت',
                      style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickDriverChip(String label, String email) {
    final isSelected = _driverEmailCtrl.text.trim() == email;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => _quickSwitchDriver(email),
      labelStyle: GoogleFonts.ibmPlexSansArabic(
        fontSize: 11,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? Colors.white : AppColors.textPrimary,
      ),
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.surfaceContainerLow,
      side: BorderSide(
        color: isSelected ? AppColors.primary : AppColors.surfaceBorder,
        width: 1,
      ),
    );
  }
}
