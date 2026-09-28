import 'package:flutter/material.dart';
import 'classroom_theme.dart';

class ClassroomSubjectCard extends StatelessWidget {
  final Map<String, dynamic> subject;
  final VoidCallback onTap;
  final VoidCallback? onMoreOptions;

  const ClassroomSubjectCard({
    super.key,
    required this.subject,
    required this.onTap,
    this.onMoreOptions,
  });

  @override
  Widget build(BuildContext context) {
    final name = subject['nombre'] ?? 'Materia';
    final desc = subject['descripcion'] ?? '';
    final curso = subject['curso'] ?? subject['curso_nombre'] ?? subject['division'] ?? '';
    
    // Teacher name resolution
    String teacherName = '';
    if (subject['profesor'] != null) {
      if (subject['profesor'] is Map) {
        final p = subject['profesor'] as Map<String, dynamic>;
        teacherName = '${p['nombre'] ?? ''} ${p['apellido'] ?? ''}'.trim();
      } else {
        teacherName = subject['profesor'].toString();
      }
    } else if (subject['profesor_nombre'] != null) {
      teacherName = subject['profesor_nombre'].toString();
    }
    if (teacherName.isEmpty) {
      teacherName = 'Profesor Asignado';
    }

    // Subtitle logic matching Google Classroom: e.g. "7°3°G1 2026" or description
    String subtitle = curso.isNotEmpty ? curso : (desc.isNotEmpty ? desc : 'Ciclo Lectivo');

    final int? subId = subject['id'] is int ? subject['id'] : null;
    final theme = ClassroomSubjectTheme.getThemeForSubject(name, subId);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            offset: const Offset(0, 4),
            blurRadius: 10,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            splashColor: Colors.white.withValues(alpha: 0.1),
            highlightColor: Colors.white.withValues(alpha: 0.05),
            child: Ink(
              height: 140,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: theme.gradientColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Stack(
                children: [
                  // Vector illustration on the right
                  Positioned.fill(
                    child: CustomPaint(
                      painter: ClassroomBannerPainter(themeType: theme.type),
                    ),
                  ),

                  // Content layer
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top row: Title + Subtitle and 3-dots menu
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.2,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    subtitle,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.85),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w400,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert_rounded, color: Colors.white, size: 22),
                              color: const Color(0xFF1E293B),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              onSelected: (val) {
                                if (val == 'open') {
                                  onTap();
                                } else if (val == 'info') {
                                  _showSubjectInfo(context, name, subtitle, teacherName, desc);
                                }
                              },
                              itemBuilder: (ctx) => [
                                const PopupMenuItem(
                                  value: 'open',
                                  child: Row(
                                    children: [
                                      Icon(Icons.open_in_new_rounded, color: Colors.white70, size: 18),
                                      SizedBox(width: 10),
                                      Text('Abrir clase', style: TextStyle(color: Colors.white, fontSize: 13)),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'info',
                                  child: Row(
                                    children: [
                                      Icon(Icons.info_outline_rounded, color: Colors.white70, size: 18),
                                      SizedBox(width: 10),
                                      Text('Detalles del curso', style: TextStyle(color: Colors.white, fontSize: 13)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),

                        const Spacer(),

                        // Bottom row: Teacher Name
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                teacherName,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showSubjectInfo(BuildContext context, String name, String subtitle, String teacher, String desc) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E2024),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade600,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14)),
                const Divider(color: Colors.white12, height: 28),
                Row(
                  children: [
                    const Icon(Icons.person_outline_rounded, color: Colors.blueAccent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Profesor: $teacher', style: const TextStyle(color: Colors.white, fontSize: 14)),
                    ),
                  ],
                ),
                if (desc.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.description_outlined, color: Colors.blueAccent, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(desc, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13)),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1967D2),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      onTap();
                    },
                    child: const Text('Entrar a la clase', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
