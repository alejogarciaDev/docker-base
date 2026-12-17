import 'package:flutter/material.dart';

/// Central Design System tokens for the School Management System (Mi Técnica).
/// Unified dark navy aesthetic with electric blue accents, clear role hierarchy,
/// and responsive system inset / safe area handling.
class SchoolTheme {
  SchoolTheme._();

  // ---------------------------------------------------------------------------
  // COLOR PALETTE
  // ---------------------------------------------------------------------------
  /// Deep navy blue background
  static const Color bgDark = Color(0xFF0A0F1D);

  /// Primary elevated surfaces (cards, drawers, modals, appbars)
  static const Color surfaceDark = Color(0xFF151F32);

  /// Slightly lighter elevated surface for nested cards and dialogs
  static const Color surfaceElevated = Color(0xFF1A263E);

  /// Subtle interactive surface (hover, active filter chips, inputs)
  static const Color surfaceSubtle = Color(0xFF22304C);

  /// Subtle border for cards and dividers
  static const Color borderSubtle = Color(0x1FFFFFFF); // ~12% white
  static const Color borderHighlight = Color(0x3338BDF8); // ~20% cyan

  /// Brand Colors
  static const Color electricBlue = Color(0xFF0EA5E9); // Sky / Electric blue
  static const Color electricCyan = Color(0xFF38BDF8); // Light Cyan
  static const Color royalBlue = Color(0xFF2563EB); // Deep Blue
  static const Color primaryBlue = Color(0xFF0284C7); // Sky 600
  static const Color primaryBlueDark = Color(0xFF1D4ED8); // Blue 700

  /// Functional Status Colors
  static const Color warning = Color(0xFFF59E0B); // Amber for warnings / pending
  static const Color warningOrange = Color(0xFFFB923C); // Orange for alerts
  static const Color success = Color(0xFF10B981); // Emerald green for approvals/done
  static const Color danger = Color(0xFFEF4444); // Red ONLY for errors & destructive

  /// Typography Colors
  static const Color textPrimary = Color(0xFFF8FAFC); // Slate 50
  static const Color textSecondary = Color(0xFF94A3B8); // Slate 400
  static const Color textMuted = Color(0xFF64748B); // Slate 500

  // ---------------------------------------------------------------------------
  // SHAPE & RADIUS
  // ---------------------------------------------------------------------------
  static final BorderRadius cardRadius = BorderRadius.circular(16);
  static final BorderRadius pillRadius = BorderRadius.circular(24);
  static final BorderRadius chipRadius = BorderRadius.circular(10);
  static final BorderRadius inputRadius = BorderRadius.circular(12);
  static final BorderRadius dialogRadius = BorderRadius.circular(20);
  static final BorderRadius modalRadius = const BorderRadius.vertical(top: Radius.circular(24));

  // ---------------------------------------------------------------------------
  // SAFE AREA / SYSTEM INSETS HELPERS
  // ---------------------------------------------------------------------------
  /// Bottom safe inset (Android 3-button bar or gesture pill).
  /// Checks both viewPadding (hardware reserved) and padding to ensure
  /// the system navigation bar is always respected even inside a SafeArea.
  static double bottomInset(BuildContext context) {
    final media = MediaQuery.of(context);
    final val = media.viewPadding.bottom > media.padding.bottom
        ? media.viewPadding.bottom
        : media.padding.bottom;
    return val;
  }

  /// Top safe inset (Status bar / camera notch / display cutout)
  static double topInset(BuildContext context) {
    final media = MediaQuery.of(context);
    final val = media.viewPadding.top > media.padding.top
        ? media.viewPadding.top
        : media.padding.top;
    return val;
  }

  /// Keyboard height when visible
  static double keyboardInset(BuildContext context) => MediaQuery.of(context).viewInsets.bottom;

  /// Comprehensive bottom padding combining safe navigation bar + optional extra margin.
  /// Enforces a minimum clearance (at least 24.0 dp) even if device insets are momentarily 0,
  /// so that buttons, list items, and interactive elements are NEVER flush against
  /// or covered by the phone's 3-button or gesture navigation bar.
  static double safeBottomPadding(BuildContext context, {double extra = 28.0}) {
    final inset = bottomInset(context);
    final effectiveInset = inset > 0 ? inset : 24.0;
    return effectiveInset + extra;
  }

  /// Bottom sheet scroll padding factoring in keyboard + system nav bar
  static EdgeInsets bottomSheetPadding(BuildContext context, {double extra = 24.0}) {
    final bottomBar = bottomInset(context);
    final effectiveBottom = bottomBar > 0 ? bottomBar : 24.0;
    final keyboard = keyboardInset(context);
    return EdgeInsets.only(
      left: 16.0,
      right: 16.0,
      top: 16.0,
      bottom: keyboard > 0 ? (keyboard + 16.0) : (effectiveBottom + extra),
    );
  }

  // ---------------------------------------------------------------------------
  // DECORATIONS & STYLES
  // ---------------------------------------------------------------------------
  /// Standard school card box decoration
  static BoxDecoration cardDecoration({
    Color? color,
    BorderRadius? borderRadius,
    Border? border,
    bool hasShadow = true,
    bool isDark = true,
  }) {
    final bgColor = color ?? (isDark ? surfaceDark : Colors.white);
    final borderColor = isDark ? borderSubtle : const Color(0xFFE2E8F0);
    return BoxDecoration(
      color: bgColor,
      borderRadius: borderRadius ?? cardRadius,
      border: border ?? Border.all(color: borderColor, width: 1),
      boxShadow: hasShadow
          ? [
              BoxShadow(
                color: isDark ? Colors.black.withOpacity(0.28) : Colors.black.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ]
          : null,
    );
  }

  /// School input decoration builder
  static InputDecoration inputDecoration({
    String? labelText,
    String? hintText,
    dynamic prefixIcon,
    Widget? suffixIcon,
    Color? fillColor,
    bool isDark = true,
  }) {
    Widget? prefixWidget;
    if (prefixIcon is IconData) {
      prefixWidget = Icon(prefixIcon, color: isDark ? electricCyan : electricBlue, size: 20);
    } else if (prefixIcon is Widget) {
      prefixWidget = prefixIcon;
    }

    final bgFill = fillColor ?? (isDark ? surfaceElevated : Colors.grey.shade100);
    final borderColor = isDark ? borderSubtle : const Color(0xFFCBD5E1);

    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixIcon: prefixWidget,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: bgFill,
      labelStyle: TextStyle(color: isDark ? textSecondary : Colors.grey.shade700, fontSize: 14),
      hintStyle: TextStyle(color: isDark ? textMuted : Colors.grey.shade500, fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: inputRadius,
        borderSide: BorderSide(color: borderColor, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: inputRadius,
        borderSide: const BorderSide(color: electricBlue, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: inputRadius,
        borderSide: const BorderSide(color: danger, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: inputRadius,
        borderSide: const BorderSide(color: danger, width: 1.5),
      ),
    );
  }
}
