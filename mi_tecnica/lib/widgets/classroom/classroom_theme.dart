import 'package:flutter/material.dart';

enum ClassroomThemeType {
  tech,       // Computers, tablets, devices
  books,      // Red books, glasses, newspaper
  medals,     // Awards, ribbons, entrepreneurship
  networks,   // Cables, hardware, maintenance
  science,    // Formulas, lab, atoms
  arts,       // Palette, music, humanities
}

class ClassroomSubjectTheme {
  final ClassroomThemeType type;
  final Color primaryColor;
  final Color secondaryColor;
  final List<Color> gradientColors;
  final IconData mainIcon;
  final IconData badgeIcon;

  const ClassroomSubjectTheme({
    required this.type,
    required this.primaryColor,
    required this.secondaryColor,
    required this.gradientColors,
    required this.mainIcon,
    required this.badgeIcon,
  });

  static ClassroomSubjectTheme getThemeForSubject(String? subjectName, int? id) {
    final name = (subjectName ?? '').toLowerCase();
    
    if (name.contains('program') || name.contains('software') || name.contains('diseño') || name.contains('comput') || name.contains('web') || name.contains('sistem') || name.contains('desarrollo')) {
      return const ClassroomSubjectTheme(
        type: ClassroomThemeType.tech,
        primaryColor: Color(0xFF1E3A5F),
        secondaryColor: Color(0xFF38BDF8),
        gradientColors: [Color(0xFF1E293B), Color(0xFF0F172A), Color(0xFF1E3A5F)],
        mainIcon: Icons.laptop_mac_rounded,
        badgeIcon: Icons.devices_rounded,
      );
    }
    
    if (name.contains('dato') || name.contains('lengua') || name.contains('literatura') || name.contains('historia') || name.contains('social')) {
      return const ClassroomSubjectTheme(
        type: ClassroomThemeType.books,
        primaryColor: Color(0xFF374151),
        secondaryColor: Color(0xFFF97316),
        gradientColors: [Color(0xFF1F2937), Color(0xFF111827), Color(0xFF374151)],
        mainIcon: Icons.menu_book_rounded,
        badgeIcon: Icons.auto_stories_rounded,
      );
    }
    
    if (name.contains('emprend') || name.contains('econom') || name.contains('gestion') || name.contains('admin') || name.contains('proyecto')) {
      return const ClassroomSubjectTheme(
        type: ClassroomThemeType.medals,
        primaryColor: Color(0xFF334155),
        secondaryColor: Color(0xFFFBBF24),
        gradientColors: [Color(0xFF1E293B), Color(0xFF0F172A), Color(0xFF334155)],
        mainIcon: Icons.military_tech_rounded,
        badgeIcon: Icons.stars_rounded,
      );
    }
    
    if (name.contains('red') || name.contains('instal') || name.contains('manten') || name.contains('electr') || name.contains('taller') || name.contains('hardware')) {
      return const ClassroomSubjectTheme(
        type: ClassroomThemeType.networks,
        primaryColor: Color(0xFF2E384D),
        secondaryColor: Color(0xFFEF4444),
        gradientColors: [Color(0xFF1E2024), Color(0xFF111827), Color(0xFF2E384D)],
        mainIcon: Icons.router_rounded,
        badgeIcon: Icons.settings_input_composite_rounded,
      );
    }
    
    if (name.contains('matemat') || name.contains('fisic') || name.contains('quimic') || name.contains('exact')) {
      return const ClassroomSubjectTheme(
        type: ClassroomThemeType.science,
        primaryColor: Color(0xFF312E81),
        secondaryColor: Color(0xFFA855F7),
        gradientColors: [Color(0xFF1E1B4B), Color(0xFF0F172A), Color(0xFF312E81)],
        mainIcon: Icons.science_rounded,
        badgeIcon: Icons.calculate_rounded,
      );
    }

    // Default cycling by ID
    final cycleIndex = ((id ?? name.hashCode.abs()) % 4);
    switch (cycleIndex) {
      case 0:
        return const ClassroomSubjectTheme(
          type: ClassroomThemeType.tech,
          primaryColor: Color(0xFF1E3A5F),
          secondaryColor: Color(0xFF38BDF8),
          gradientColors: [Color(0xFF1E293B), Color(0xFF0F172A), Color(0xFF1E3A5F)],
          mainIcon: Icons.laptop_mac_rounded,
          badgeIcon: Icons.devices_rounded,
        );
      case 1:
        return const ClassroomSubjectTheme(
          type: ClassroomThemeType.books,
          primaryColor: Color(0xFF374151),
          secondaryColor: Color(0xFFF97316),
          gradientColors: [Color(0xFF1F2937), Color(0xFF111827), Color(0xFF374151)],
          mainIcon: Icons.menu_book_rounded,
          badgeIcon: Icons.auto_stories_rounded,
        );
      case 2:
        return const ClassroomSubjectTheme(
          type: ClassroomThemeType.medals,
          primaryColor: Color(0xFF334155),
          secondaryColor: Color(0xFFFBBF24),
          gradientColors: [Color(0xFF1E293B), Color(0xFF0F172A), Color(0xFF334155)],
          mainIcon: Icons.military_tech_rounded,
          badgeIcon: Icons.stars_rounded,
        );
      default:
        return const ClassroomSubjectTheme(
          type: ClassroomThemeType.networks,
          primaryColor: Color(0xFF2E384D),
          secondaryColor: Color(0xFFEF4444),
          gradientColors: [Color(0xFF1E2024), Color(0xFF111827), Color(0xFF2E384D)],
          mainIcon: Icons.router_rounded,
          badgeIcon: Icons.settings_input_composite_rounded,
        );
    }
  }
}

/// Custom painter for Classroom-style vector background art
class ClassroomBannerPainter extends CustomPainter {
  final ClassroomThemeType themeType;

  ClassroomBannerPainter({required this.themeType});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    switch (themeType) {
      case ClassroomThemeType.tech:
        // Stylized tablet, phone, keyboard & glowing screens on right
        _drawTechIllustration(canvas, w, h);
        break;
      case ClassroomThemeType.books:
        // Stylized red book, glasses, notebook on right
        _drawBooksIllustration(canvas, w, h);
        break;
      case ClassroomThemeType.medals:
        // Stylized gold medal, ribbon, award coin
        _drawMedalsIllustration(canvas, w, h);
        break;
      case ClassroomThemeType.networks:
        // Stylized red manual, cables, hardware elements
        _drawNetworksIllustration(canvas, w, h);
        break;
      case ClassroomThemeType.science:
        _drawScienceIllustration(canvas, w, h);
        break;
      case ClassroomThemeType.arts:
        _drawArtsIllustration(canvas, w, h);
        break;
    }
  }

  void _drawTechIllustration(Canvas canvas, double w, double h) {
    // Angled tablet 1
    final tabletPaint = Paint()..color = const Color(0xFF2563EB).withValues(alpha: 0.35);
    final tabletBorder = Paint()
      ..color = const Color(0xFF60A5FA).withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.save();
    canvas.translate(w - 70, h * 0.25);
    canvas.rotate(-0.25);
    final rect1 = RRect.fromRectAndRadius(const Rect.fromLTWH(-35, -25, 75, 55), const Radius.circular(8));
    canvas.drawRRect(rect1, tabletPaint);
    canvas.drawRRect(rect1, tabletBorder);
    // Screen line
    final linePaint = Paint()
      ..color = const Color(0xFF93C5FD).withValues(alpha: 0.4)
      ..strokeWidth = 2;
    canvas.drawLine(const Offset(-20, -10), const Offset(20, -10), linePaint);
    canvas.drawLine(const Offset(-20, 0), const Offset(15, 0), linePaint);
    canvas.drawLine(const Offset(-20, 10), const Offset(10, 10), linePaint);
    canvas.restore();

    // Smartphone
    final phonePaint = Paint()..color = const Color(0xFF0284C7).withValues(alpha: 0.4);
    final phoneBorder = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.save();
    canvas.translate(w - 110, h * 0.65);
    canvas.rotate(0.2);
    final rect2 = RRect.fromRectAndRadius(const Rect.fromLTWH(-20, -32, 40, 64), const Radius.circular(6));
    canvas.drawRRect(rect2, phonePaint);
    canvas.drawRRect(rect2, phoneBorder);
    canvas.restore();

    // Angled laptop base
    final laptopPaint = Paint()..color = const Color(0xFF3B82F6).withValues(alpha: 0.25);
    canvas.save();
    canvas.translate(w - 30, h * 0.75);
    final rect3 = RRect.fromRectAndRadius(const Rect.fromLTWH(-40, -15, 80, 45), const Radius.circular(6));
    canvas.drawRRect(rect3, laptopPaint);
    canvas.restore();
  }

  void _drawBooksIllustration(Canvas canvas, double w, double h) {
    // Red book angled
    final bookPaint = Paint()..color = const Color(0xFFDC2626).withValues(alpha: 0.85);
    final bookSpine = Paint()..color = const Color(0xFFB91C1C);
    final bookDetails = Paint()
      ..color = const Color(0xFFFCA5A5).withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.save();
    canvas.translate(w - 75, h * 0.55);
    canvas.rotate(0.15);
    final bookRect = RRect.fromRectAndRadius(const Rect.fromLTWH(-36, -46, 72, 92), const Radius.circular(6));
    canvas.drawRRect(bookRect, bookPaint);
    // Spine
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-36, -46, 12, 92), const Radius.circular(4)),
      bookSpine,
    );
    // Bookmark or lines
    canvas.drawLine(const Offset(-10, -20), const Offset(15, -20), bookDetails);
    canvas.drawLine(const Offset(-10, -10), const Offset(15, -10), bookDetails);
    canvas.restore();

    // Glasses outline behind/above
    final glassPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(Offset(w - 120, h * 0.35), 14, glassPaint);
    canvas.drawCircle(Offset(w - 85, h * 0.35), 14, glassPaint);
    canvas.drawLine(Offset(w - 106, h * 0.35), Offset(w - 99, h * 0.35), glassPaint);
  }

  void _drawMedalsIllustration(Canvas canvas, double w, double h) {
    // Gold Medal Ribbon
    final ribbonPaint = Paint()..color = const Color(0xFFF97316).withValues(alpha: 0.6);
    final path = Path()
      ..moveTo(w - 80, h * 0.85)
      ..lineTo(w - 110, h * 0.95)
      ..lineTo(w - 70, h * 0.6)
      ..close();
    canvas.drawPath(path, ribbonPaint);

    // Gold Medal circle
    final medalOuter = Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.9);
    final medalInner = Paint()..color = const Color(0xFFD97706);
    final starPaint = Paint()
      ..color = const Color(0xFFFEF3C7)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(w - 65, h * 0.6), 28, medalOuter);
    canvas.drawCircle(Offset(w - 65, h * 0.6), 23, medalInner);

    // Subtle star in the center
    final starPath = Path();
    const starCenter = Offset(-65, 0);
    // Draw simple polygon
    canvas.save();
    canvas.translate(w, h * 0.6);
    starPath.moveTo(starCenter.dx, starCenter.dy - 10);
    starPath.lineTo(starCenter.dx + 3, starCenter.dy - 3);
    starPath.lineTo(starCenter.dx + 10, starCenter.dy - 3);
    starPath.lineTo(starCenter.dx + 5, starCenter.dy + 2);
    starPath.lineTo(starCenter.dx + 7, starCenter.dy + 9);
    starPath.lineTo(starCenter.dx, starCenter.dy + 5);
    starPath.lineTo(starCenter.dx - 7, starCenter.dy + 9);
    starPath.lineTo(starCenter.dx - 5, starCenter.dy + 2);
    starPath.lineTo(starCenter.dx - 10, starCenter.dy - 3);
    starPath.lineTo(starCenter.dx - 3, starCenter.dy - 3);
    starPath.close();
    canvas.drawPath(starPath, starPaint);
    canvas.restore();

    // Floating subtle coins / particles
    final coinPaint = Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.35);
    canvas.drawCircle(Offset(w - 120, h * 0.35), 10, coinPaint);
    canvas.drawCircle(Offset(w - 110, h * 0.65), 5, coinPaint);
  }

  void _drawNetworksIllustration(Canvas canvas, double w, double h) {
    // Red/Orange book/manual
    final manualPaint = Paint()..color = const Color(0xFFEA580C).withValues(alpha: 0.85);
    canvas.save();
    canvas.translate(w - 75, h * 0.65);
    canvas.rotate(0.2);
    final rect = RRect.fromRectAndRadius(const Rect.fromLTWH(-32, -45, 64, 90), const Radius.circular(5));
    canvas.drawRRect(rect, manualPaint);
    canvas.restore();

    // Network cables / lines
    final cablePaint = Paint()
      ..color = const Color(0xFFF43F5E).withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    final cablePath = Path()
      ..moveTo(w - 140, h * 0.3)
      ..cubicTo(w - 100, h * 0.2, w - 80, h * 0.45, w - 40, h * 0.35);
    canvas.drawPath(cablePath, cablePaint);

    final nodePaint = Paint()..color = const Color(0xFFFDA4AF);
    canvas.drawCircle(Offset(w - 140, h * 0.3), 5, nodePaint);
    canvas.drawCircle(Offset(w - 40, h * 0.35), 5, nodePaint);
  }

  void _drawScienceIllustration(Canvas canvas, double w, double h) {
    final flaskPaint = Paint()
      ..color = const Color(0xFFA855F7).withValues(alpha: 0.4)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = const Color(0xFFC084FC).withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.save();
    canvas.translate(w - 70, h * 0.5);
    final flask = Path()
      ..moveTo(-8, -30)
      ..lineTo(8, -30)
      ..lineTo(8, -15)
      ..lineTo(28, 25)
      ..lineTo(-28, 25)
      ..lineTo(-8, -15)
      ..close();
    canvas.drawPath(flask, flaskPaint);
    canvas.drawPath(flask, strokePaint);
    canvas.restore();
  }

  void _drawArtsIllustration(Canvas canvas, double w, double h) {
    final palettePaint = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w - 65, h * 0.5), 32, palettePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
