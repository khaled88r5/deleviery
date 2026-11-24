import 'package:flutter/material.dart';

/// Design tokens for "مسار - Masar" Delivery Management System.
/// Primary Palette: Logistics Cobalt `#00376C`, Clean Surface `#F9F9FF`, Pure Card `#FFFFFF`
class AppColors {
  AppColors._();

  // Primary Palette (Cobalt)
  static const Color primary = Color(0xFF00376C);              // Brand Cobalt
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFF134E8E);     // Darker container
  static const Color onPrimaryContainer = Color(0xFF9AC1FF);   // High-contrast text on container
  static const Color primaryLight = Color(0xFF1E6091);
  static const Color primaryDark = Color(0xFF002244);
  static const Color primarySoft = Color(0xFFEAF1FB);          // 10% tint for tags/pills
  static const Color primarySubtle = Color(0xFFF0F5FA);

  // Secondary Palette (Slate Blue)
  static const Color secondary = Color(0xFF4F5F7A);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color secondaryContainer = Color(0xFFCADBFB);
  static const Color onSecondaryContainer = Color(0xFF20314A);

  // Tertiary / Warm Amber
  static const Color tertiary = Color(0xFF5A2A00);
  static const Color tertiaryContainer = Color(0xFF7C3C00);

  // Warning (Status Pending / In-Transit Amber)
  static const Color warning = Color(0xFFB45309);
  static const Color warningContainer = Color(0xFFFEF3C7);
  static const Color onWarningContainer = Color(0xFF78350F);

  // Success (Delivered / Online Green)
  static const Color success = Color(0xFF15803D);
  static const Color successContainer = Color(0xFFDCFCE7);
  static const Color onSuccessContainer = Color(0xFF14532D);

  // Error (Failed / Alert Red)
  static const Color error = Color(0xFFBA1A1A);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);

  // Backgrounds & Surface Layering (Material 3 Surface Hierarchy)
  static const Color background = Color(0xFFF9F9FF);
  static const Color surface = Color(0xFFF9F9FF);
  static const Color surfaceElevated = Color(0xFFFFFFFF);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF); // Pure white card surface
  static const Color surfaceContainerLow = Color(0xFFF3F3F9);    // Subtle table / section background
  static const Color surfaceContainer = Color(0xFFEDEDF3);       // Container inputs
  static const Color surfaceContainerHigh = Color(0xFFE7E8EE);
  static const Color surfaceLightBlue = Color(0xFFEAF1FB);
  static const Color surfaceBorder = Color(0xFFC2C6D2);          // outline-variant
  static const Color outline = Color(0xFF737781);
  static const Color divider = Color(0xFFDEE2EE);

  // Typography
  static const Color textPrimary = Color(0xFF191C20);            // On-surface dark
  static const Color textSecondary = Color(0xFF424750);          // On-surface-variant
  static const Color textMuted = Color(0xFF737781);              // Slate muted
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  // Status mapping compatibility
  static const Color statusPending = Color(0xFFB45309);
  static const Color statusPendingBg = Color(0xFFFEF3C7);
  static const Color statusAssigned = Color(0xFF00376C);
  static const Color statusAssignedBg = Color(0xFFCADBFB);
  static const Color statusPickedUp = Color(0xFF4F5F7A);
  static const Color statusPickedUpBg = Color(0xFFDEE2EE);
  static const Color statusDelivered = Color(0xFF15803D);
  static const Color statusDeliveredBg = Color(0xFFDCFCE7);
  static const Color statusFailed = Color(0xFFBA1A1A);
  static const Color statusFailedBg = Color(0xFFFFDAD6);

  // Driver Status
  static const Color driverOnline = Color(0xFF15803D);
  static const Color driverOffline = Color(0xFF737781);
  static const Color driverBusy = Color(0xFFB45309);

  // Elevation & Shadows
  static List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: const Color(0xFF000000).withValues(alpha: 0.04),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> get floatingShadow => [
    BoxShadow(
      color: const Color(0xFF00376C).withValues(alpha: 0.12),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];
}
