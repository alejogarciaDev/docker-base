import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/school_theme.dart';

class MisNotasView extends StatefulWidget {
  final int? studentId; // If null, fetches current user's student profile
  const MisNotasView({super.key, this.studentId});

  @override
  State<MisNotasView> createState() => _MisNotasViewState();
}

class _MisNotasViewState extends State<MisNotasView> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _resumen;
  String _activeTab = 'actual'; // 'actual' | 'anteriores'

  @override
  void initState() {
    super.initState();
    _loadAcademicSummary();
  }

  Future<void> _loadAcademicSummary() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    if (apiUrl.isEmpty || token.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'No se ha configurado la sesión escolar.';
      });
      return;
    }

    try {
      Map<String, dynamic> data = {};

      if (widget.studentId != null) {
        data = await ApiClient.getSchoolMapData(
          apiUrl,
          '/calificaciones/alumno/${widget.studentId}/resumen-completo',
          token,
        );
      } else {
        try {
          data = await ApiClient.getSchoolMapData(
            apiUrl,
            '/calificaciones/mi-resumen',
            token,
          );
        } catch (_) {
          // Fallback: try finding student ID through /alumnos/me or /alumnos/
          try {
            final meProfile = await ApiClient.getSchoolMapData(apiUrl, '/alumnos/me', token);
            final sId = meProfile['id'];
            if (sId != null) {
              data = await ApiClient.getSchoolMapData(
                apiUrl,
                '/calificaciones/alumno/$sId/resumen-completo',
                token,
              );
            }
          } catch (e2) {
            // Second fallback: fetch alumnos list and pick matching or first
            final alumnos = await ApiClient.getSchoolData(apiUrl, '/alumnos/', token);
            if (alumnos.isNotEmpty) {
              final myUserId = auth.currentUser?.id;
              final matching = alumnos.firstWhere(
                (a) => a['user_id'] == myUserId || a['dni'] == auth.currentUser?.dni,
                orElse: () => alumnos.first,
              );
              final sId = matching['id'];
              data = await ApiClient.getSchoolMapData(
                apiUrl,
                '/calificaciones/alumno/$sId/resumen-completo',
                token,
              );
            } else {
              throw Exception('No se encontró información académica para este alumno.');
            }
          }
        }
      }

      // Cache locally
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_mis_notas_summary', jsonEncode(data));
      } catch (_) {}

      if (mounted) {
        setState(() {
          _resumen = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      // Try local cache
      try {
        final prefs = await SharedPreferences.getInstance();
        final cached = prefs.getString('cached_mis_notas_summary');
        if (cached != null) {
          if (mounted) {
            setState(() {
              _resumen = jsonDecode(cached) as Map<String, dynamic>;
              _isLoading = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Sin conexión. Mostrando calificaciones guardadas localmente.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
            return;
          }
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Color _getGradeColor(dynamic grade) {
    if (grade == null) return Colors.grey;
    final numVal = double.tryParse(grade.toString()) ?? 0;
    if (numVal >= 7.0) return const Color(0xFF22C55E); // Green
    if (numVal >= 4.0) return const Color(0xFFF59E0B); // Amber
    return const Color(0xFFEF4444); // Red
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: SchoolTheme.electricCyan),
            const SizedBox(height: 16),
            Text(
              'Cargando historial y calificaciones...',
              style: TextStyle(color: isDark ? SchoolTheme.textSecondary : Colors.black54),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null && _resumen == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, color: SchoolTheme.danger, size: 54),
              const SizedBox(height: 14),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: isDark ? SchoolTheme.textPrimary : Colors.black87, fontSize: 15),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: SchoolTheme.electricBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _loadAcademicSummary,
              ),
            ],
          ),
        ),
      );
    }

    final alumno = _resumen?['alumno'] as Map<String, dynamic>? ?? {};
    final materias = (_resumen?['materias'] as List<dynamic>?) ?? [];
    final pruebas = (_resumen?['evaluaciones_pruebas'] as List<dynamic>?) ?? [];
    final trabajos = (_resumen?['trabajos_practicos_campus'] as List<dynamic>?) ?? [];
    final boletines = (_resumen?['boletines_publicados'] as List<dynamic>?) ?? [];
    final aniosAnteriores = (_resumen?['historial_anios_anteriores'] as List<dynamic>?) ?? [];

    final nombreAlumno = alumno['nombre'] ?? 'Alumno';
    final curso = alumno['curso_actual'] ?? '1° 1°';
    final anioActual = alumno['anio_actual'] ?? '2026';
    final promedioGeneral = alumno['promedio_general'];

    return RefreshIndicator(
      onRefresh: _loadAcademicSummary,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          SchoolTheme.safeBottomPadding(context, extra: 40),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Tarjeta de Encabezado Principal del Estudiante
            _buildStudentHeaderCard(
              isDark: isDark,
              nombre: nombreAlumno,
              curso: curso,
              anio: anioActual,
              dni: alumno['dni'] ?? '',
              legajo: alumno['legajo'] ?? '',
              promedioGeneral: promedioGeneral,
            ),
            const SizedBox(height: 16),

            // 2. Selector de Pestañas: [ Ciclo Actual ] vs [ Años Anteriores (Boletines Viejos) ]
            _buildTabSelector(isDark: isDark, aniosAnterioresCount: aniosAnteriores.length),
            const SizedBox(height: 18),

            // 3. Vista correspondiente
            if (_activeTab == 'actual') ...[
              // Sección Boletín Oficial Publicado
              _buildOfficialBulletinSection(isDark: isDark, boletines: boletines, alumno: alumno, materias: materias),
              const SizedBox(height: 20),

              // Sección Calificaciones por Materia
              _buildSubjectsGradesSection(isDark: isDark, materias: materias),
              const SizedBox(height: 24),

              // Sección Pruebas y Evaluaciones con Fecha (Cargadas por Docentes)
              _buildDateEvaluationsSection(isDark: isDark, pruebas: pruebas),
              const SizedBox(height: 24),

              // Sección Trabajos Prácticos del Campus Calificados
              _buildCampusTasksSection(isDark: isDark, trabajos: trabajos),
            ] else ...[
              // Pestaña de Años Anteriores / Boletines Viejos
              _buildPastYearsSection(isDark: isDark, aniosAnteriores: aniosAnteriores, alumno: alumno),
            ],
          ],
        ),
      ),
    );
  }

  // --- WIDGETS DE ENCABEZADO Y TABS ---

  Widget _buildStudentHeaderCard({
    required bool isDark,
    required String nombre,
    required String curso,
    required String anio,
    required String dni,
    required String legajo,
    required dynamic promedioGeneral,
  }) {
    final promVal = promedioGeneral != null ? double.tryParse(promedioGeneral.toString()) : null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? SchoolTheme.surfaceElevated : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? SchoolTheme.electricBlue.withOpacity(0.3) : Colors.black12,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.35 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Avatar
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [SchoolTheme.royalBlue, SchoolTheme.electricCyan],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: SchoolTheme.electricCyan.withOpacity(0.3),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    nombre.isNotEmpty ? nombre[0].toUpperCase() : 'A',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Datos del Alumno
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nombre,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: SchoolTheme.electricBlue.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: SchoolTheme.electricBlue.withOpacity(0.35)),
                          ),
                          child: Text(
                            curso,
                            style: const TextStyle(
                              color: SchoolTheme.electricCyan,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Text(
                          'Ciclo $anio',
                          style: TextStyle(
                            color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                    if (dni.isNotEmpty || legajo.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${dni.isNotEmpty ? "DNI: $dni" : ""}${dni.isNotEmpty && legajo.isNotEmpty ? " • " : ""}${legajo.isNotEmpty ? "Leg: $legajo" : ""}',
                        style: TextStyle(
                          color: isDark ? Colors.white38 : Colors.black38,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Promedio General Highlight
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _getGradeColor(promVal).withOpacity(0.4),
                  ),
                ),
                child: Column(
                  children: [
                    const Text(
                      'PROMEDIO',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      promVal != null ? promVal.toStringAsFixed(2) : '--',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _getGradeColor(promVal),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabSelector({required bool isDark, required int aniosAnterioresCount}) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? SchoolTheme.surfaceDark : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _activeTab = 'actual'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _activeTab == 'actual'
                      ? (isDark ? SchoolTheme.royalBlue : Colors.white)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _activeTab == 'actual'
                      ? [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 16,
                      color: _activeTab == 'actual'
                          ? Colors.white
                          : (isDark ? SchoolTheme.textSecondary : Colors.black54),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Ciclo Actual (2026)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: _activeTab == 'actual' ? FontWeight.bold : FontWeight.normal,
                          color: _activeTab == 'actual'
                              ? Colors.white
                              : (isDark ? SchoolTheme.textSecondary : Colors.black54),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _activeTab = 'anteriores'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _activeTab == 'anteriores'
                      ? (isDark ? SchoolTheme.royalBlue : Colors.white)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _activeTab == 'anteriores'
                      ? [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.history_edu_rounded,
                      size: 16,
                      color: _activeTab == 'anteriores'
                          ? Colors.white
                          : (isDark ? SchoolTheme.textSecondary : Colors.black54),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Años Anteriores',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: _activeTab == 'anteriores' ? FontWeight.bold : FontWeight.normal,
                          color: _activeTab == 'anteriores'
                              ? Colors.white
                              : (isDark ? SchoolTheme.textSecondary : Colors.black54),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- SECCIÓN BOLETÍN OFICIAL ---

  Widget _buildOfficialBulletinSection({
    required bool isDark,
    required List<dynamic> boletines,
    required Map<String, dynamic> alumno,
    required List<dynamic> materias,
  }) {
    final hasPublished = boletines.isNotEmpty;
    final latestBulletin = hasPublished ? boletines.first as Map<String, dynamic> : null;

    if (hasPublished && latestBulletin != null) {
      final fechaPub = latestBulletin['fecha_publicacion'] ?? '';
      final periodo = latestBulletin['periodo'] ?? 'Ciclo Lectivo';
      final observaciones = latestBulletin['observaciones'] ?? '';

      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            colors: isDark
                ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                : [const Color(0xFFEFF6FF), Colors.white],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: const Color(0xFF22C55E).withOpacity(0.5),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF22C55E).withOpacity(0.15),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(18.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E).withOpacity(0.18),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.verified_rounded, color: Color(0xFF22C55E), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Boletín Oficial Publicado',
                          style: TextStyle(
                            color: Color(0xFF22C55E),
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'Emitido por Preceptoría • Período: $periodo',
                          style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.black54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'OFICIAL',
                      style: TextStyle(
                        color: Color(0xFF22C55E),
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              if (observaciones.toString().trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.03),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.comment_bank_outlined, size: 16, color: Colors.grey),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Preceptor: "$observaciones"',
                          style: TextStyle(
                            fontStyle: FontStyle.italic,
                            fontSize: 12,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.chrome_reader_mode_rounded, size: 18),
                  label: const Text('Ver Boletín Oficial Completo', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF22C55E),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  onPressed: () => _showOfficialBulletinModal(context, latestBulletin, alumno, materias),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Si aún no está publicado por el preceptor
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? SchoolTheme.surfaceSubtle : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.pending_actions_rounded, color: Colors.amber, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Boletín Oficial en Preparación',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Preceptoría está consolidando las notas del período. Las calificaciones individuales se actualizan en tiempo real abajo.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- SECCIÓN CALIFICACIONES POR MATERIA ---

  Widget _buildSubjectsGradesSection({required bool isDark, required List<dynamic> materias}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Calificaciones por Materia',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isDark ? SchoolTheme.textPrimary : Colors.black87,
              ),
            ),
            Text(
              '${materias.length} materias',
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? SchoolTheme.textSecondary : Colors.black54,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (materias.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? SchoolTheme.surfaceElevated : Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Center(
              child: Text('No hay materias registradas para este ciclo lectivo.'),
            ),
          )
        else
          ...materias.map((m) => _buildSubjectGradeCard(isDark: isDark, subject: m)),
      ],
    );
  }

  Widget _buildSubjectGradeCard({required bool isDark, required dynamic subject}) {
    final nombre = subject['materia_nombre'] ?? 'Materia';
    final profesor = subject['profesor_nombre'] ?? 'Docente Asignado';
    final n1 = subject['trimestre_1'];
    final n2 = subject['trimestre_2'];
    final n3 = subject['trimestre_3'];
    final finalScore = subject['final'] ?? subject['promedio'];
    final numFinal = finalScore != null ? double.tryParse(finalScore.toString()) : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? SchoolTheme.surfaceElevated : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Titulo de Materia y Nota Final
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nombre,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profesor,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _getGradeColor(numFinal).withOpacity(0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _getGradeColor(numFinal).withOpacity(0.35)),
                ),
                child: Column(
                  children: [
                    const Text('FINAL', style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: Colors.grey)),
                    Text(
                      numFinal != null ? numFinal.toStringAsFixed(1) : '--',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _getGradeColor(numFinal),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: Colors.white12),
          const SizedBox(height: 10),

          // Chips de los 3 Trimestres
          Row(
            children: [
              _buildPeriodPill(label: '1° Trim', grade: n1, isDark: isDark),
              const SizedBox(width: 8),
              _buildPeriodPill(label: '2° Trim', grade: n2, isDark: isDark),
              const SizedBox(width: 8),
              _buildPeriodPill(label: '3° Trim', grade: n3, isDark: isDark),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodPill({required String label, required dynamic grade, required bool isDark}) {
    final hasGrade = grade != null;
    final color = _getGradeColor(grade);

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        decoration: BoxDecoration(
          color: hasGrade ? color.withOpacity(0.12) : (isDark ? Colors.white.withOpacity(0.04) : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: hasGrade ? color.withOpacity(0.3) : Colors.transparent,
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              hasGrade ? grade.toString() : '-',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: hasGrade ? color : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- SECCIÓN PRUEBAS Y EVALUACIONES CON FECHA ---

  Widget _buildDateEvaluationsSection({required bool isDark, required List<dynamic> pruebas}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.event_note_rounded, size: 18, color: SchoolTheme.electricCyan),
                const SizedBox(width: 8),
                Text(
                  'Pruebas y Evaluaciones con Fecha',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                  ),
                ),
              ],
            ),
            Text(
              '${pruebas.length} prueba(s)',
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? SchoolTheme.textSecondary : Colors.black54,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (pruebas.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? SchoolTheme.surfaceElevated : Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                'No se registran pruebas cargadas con fecha aún en este ciclo.',
                style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, fontSize: 13),
              ),
            ),
          )
        else
          ...pruebas.map((p) => _buildSingleEvaluationCard(isDark: isDark, evalItem: p)),
      ],
    );
  }

  Widget _buildSingleEvaluationCard({required bool isDark, required dynamic evalItem}) {
    final titulo = evalItem['titulo'] ?? 'Evaluación';
    final materia = evalItem['materia_nombre'] ?? 'Materia';
    final fecha = evalItem['fecha'] ?? '';
    final tipo = evalItem['tipo'] ?? 'Prueba';
    final nota = evalItem['nota'];
    final obs = evalItem['observacion'] ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? SchoolTheme.surfaceElevated : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade200),
      ),
      child: Row(
        children: [
          // Icono Fecha
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: SchoolTheme.electricBlue.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                const Icon(Icons.date_range_rounded, size: 16, color: SchoolTheme.electricCyan),
                const SizedBox(height: 2),
                Text(
                  fecha.isNotEmpty ? fecha.substring(fecha.length > 5 ? 5 : 0) : 'Fecha',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: SchoolTheme.electricCyan),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),

          // Título y Materia
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$materia • $tipo',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                  ),
                ),
                if (obs.toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Obs: $obs',
                    style: TextStyle(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                      color: isDark ? Colors.white60 : Colors.black45,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Calificación obtenida
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _getGradeColor(nota).withOpacity(0.18),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _getGradeColor(nota).withOpacity(0.35)),
            ),
            child: Text(
              nota != null ? nota.toString() : '--',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: _getGradeColor(nota),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- SECCIÓN TRABAJOS PRÁCTICOS DEL CAMPUS ---

  Widget _buildCampusTasksSection({required bool isDark, required List<dynamic> trabajos}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.assignment_turned_in_rounded, size: 18, color: Colors.amber),
                const SizedBox(width: 8),
                Text(
                  'Trabajos Prácticos del Campus',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                  ),
                ),
              ],
            ),
            Text(
              '${trabajos.length} calificados',
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? SchoolTheme.textSecondary : Colors.black54,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (trabajos.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? SchoolTheme.surfaceElevated : Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                'No se registran entregas con devolución aún.',
                style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, fontSize: 13),
              ),
            ),
          )
        else
          ...trabajos.map((t) => _buildCampusTaskCard(isDark: isDark, taskItem: t)),
      ],
    );
  }

  Widget _buildCampusTaskCard({required bool isDark, required dynamic taskItem}) {
    final titulo = taskItem['tarea_titulo'] ?? 'Trabajo Práctico';
    final materia = taskItem['materia_nombre'] ?? 'Campus';
    final fecha = taskItem['fecha_entrega'] ?? '';
    final nota = taskItem['nota'];
    final feedback = taskItem['feedback'] ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? SchoolTheme.surfaceElevated : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$materia ${fecha.isNotEmpty ? "• $fecha" : ""}',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _getGradeColor(nota).withOpacity(0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$nota / 10',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: _getGradeColor(nota),
                  ),
                ),
              ),
            ],
          ),
          if (feedback.toString().trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.03),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.rate_review_outlined, size: 14, color: Colors.grey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Devolución: $feedback',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- SECCIÓN AÑOS ANTERIORES (BOLETINES VIEJOS) ---

  Widget _buildPastYearsSection({
    required bool isDark,
    required List<dynamic> aniosAnteriores,
    required Map<String, dynamic> alumno,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Historial de Ciclos Anteriores (Boletines Viejos)',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isDark ? SchoolTheme.textPrimary : Colors.black87,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Consulta tus notas finales y boletines acumulados en años previos.',
          style: TextStyle(
            fontSize: 12.5,
            color: isDark ? SchoolTheme.textSecondary : Colors.black54,
          ),
        ),
        const SizedBox(height: 14),

        if (aniosAnteriores.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? SchoolTheme.surfaceElevated : Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Center(
              child: Text('No hay registros de años anteriores para este alumno.'),
            ),
          )
        else
          ...aniosAnteriores.map((h) => _buildPastYearCard(isDark: isDark, item: h, alumno: alumno)),
      ],
    );
  }

  Widget _buildPastYearCard({
    required bool isDark,
    required dynamic item,
    required Map<String, dynamic> alumno,
  }) {
    final anio = item['anio'] ?? 'Año';
    final curso = item['curso'] ?? 'Curso';
    final repitio = item['repitio'] == true;
    final obs = item['observaciones'] ?? '';
    final promHist = item['promedio_historico'] ?? 8.5;
    final materiasPrevias = (item['materias'] as List<dynamic>?) ?? [];

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDark ? SchoolTheme.surfaceElevated : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: SchoolTheme.royalBlue,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    anio.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        curso.toString(),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                        ),
                      ),
                      Text(
                        repitio ? 'Condición: Repitente' : 'Condición: Promovido / Regular',
                        style: TextStyle(
                          fontSize: 12,
                          color: repitio ? SchoolTheme.danger : const Color(0xFF22C55E),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF22C55E).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Prom: $promHist',
                    style: const TextStyle(
                      color: Color(0xFF22C55E),
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            if (obs.toString().trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Dictamen: "$obs"',
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.history_toggle_off_rounded, size: 16),
                label: const Text('Ver Boletín Completo de este Año'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: isDark ? SchoolTheme.electricCyan : SchoolTheme.royalBlue,
                  side: BorderSide(
                    color: isDark ? SchoolTheme.electricBlue.withOpacity(0.4) : Colors.black26,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                onPressed: () => _showHistoricBulletinModal(
                  context: context,
                  anio: anio.toString(),
                  curso: curso.toString(),
                  alumno: alumno,
                  materias: materiasPrevias,
                  promedio: promHist.toString(),
                  observaciones: obs.toString(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- MODALES DE BOLETÍN OFICIAL Y VIEJO ---

  void _showOfficialBulletinModal(
    BuildContext context,
    Map<String, dynamic> boletin,
    Map<String, dynamic> alumno,
    List<dynamic> materias,
  ) {
    final periodo = boletin['periodo'] ?? 'Ciclo Anual';
    final anio = boletin['anio_lectivo'] ?? '2026';
    final curso = boletin['curso'] ?? alumno['curso_actual'] ?? '';
    final fecha = boletin['fecha_publicacion'] ?? '';
    final obs = boletin['observaciones'] ?? '';

    // Si viene contenido específico en el boletín, usarlo; si no, usar materias del resumen
    final contenido = boletin['contenido'] as Map<String, dynamic>?;
    final materiasData = (contenido != null && contenido['materias'] != null)
        ? (contenido['materias'] as List<dynamic>)
        : materias;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.9,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                SchoolTheme.safeBottomPadding(context, extra: 24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade600,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Cabecera Formal del Boletín
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.account_balance_rounded, color: SchoolTheme.electricCyan, size: 36),
                        const SizedBox(height: 8),
                        const Text(
                          'ESCUELA DE EDUCACIÓN SECUNDARIA TÉCNICA',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'BOLETÍN OFICIAL DE CALIFICACIONES • $periodo',
                          style: const TextStyle(
                            color: SchoolTheme.electricCyan,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        const Divider(color: Colors.white12, height: 1),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Alumno: ${alumno['nombre'] ?? ''}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                            Text('Curso: $curso', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('DNI: ${alumno['dni'] ?? ''}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                            Text('Ciclo: $anio', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Tabla de Materias y Calificaciones
                  const Text(
                    'Registro de Calificaciones Oficiales',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 10),

                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Table(
                      columnWidths: const {
                        0: FlexColumnWidth(3),
                        1: FlexColumnWidth(1.2),
                        2: FlexColumnWidth(1.2),
                        3: FlexColumnWidth(1.2),
                        4: FlexColumnWidth(1.4),
                      },
                      border: TableBorder(
                        horizontalInside: BorderSide(color: Colors.white.withOpacity(0.08)),
                      ),
                      children: [
                        // Encabezado
                        TableRow(
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                          ),
                          children: const [
                            Padding(
                              padding: EdgeInsets.all(10.0),
                              child: Text('Materia', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                            Padding(
                              padding: EdgeInsets.all(10.0),
                              child: Text('1°T', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                            Padding(
                              padding: EdgeInsets.all(10.0),
                              child: Text('2°T', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                            Padding(
                              padding: EdgeInsets.all(10.0),
                              child: Text('3°T', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                            Padding(
                              padding: EdgeInsets.all(10.0),
                              child: Text('Final', textAlign: TextAlign.center, style: TextStyle(color: SchoolTheme.electricCyan, fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ],
                        ),
                        // Filas
                        ...materiasData.map((m) {
                          final nom = m['materia_nombre'] ?? m['nombre'] ?? '';
                          dynamic n1, n2, n3, nf;
                          if (m['notas'] is Map) {
                            n1 = m['notas']['trimestre_1'];
                            n2 = m['notas']['trimestre_2'];
                            n3 = m['notas']['trimestre_3'];
                            nf = m['notas']['final'];
                          } else {
                            n1 = m['trimestre_1'];
                            n2 = m['trimestre_2'];
                            n3 = m['trimestre_3'];
                            nf = m['final'] ?? m['promedio'];
                          }

                          return TableRow(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                child: Text(nom, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500)),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Text(n1 != null ? n1.toString() : '-', textAlign: TextAlign.center, style: TextStyle(color: _getGradeColor(n1), fontSize: 12.5)),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Text(n2 != null ? n2.toString() : '-', textAlign: TextAlign.center, style: TextStyle(color: _getGradeColor(n2), fontSize: 12.5)),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Text(n3 != null ? n3.toString() : '-', textAlign: TextAlign.center, style: TextStyle(color: _getGradeColor(n3), fontSize: 12.5)),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Text(nf != null ? nf.toString() : '-', textAlign: TextAlign.center, style: TextStyle(color: _getGradeColor(nf), fontWeight: FontWeight.bold, fontSize: 13)),
                              ),
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Observaciones de Preceptoría y Firma
                  if (obs.toString().trim().isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Observaciones Generales de Preceptoría:', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text(obs.toString(), style: const TextStyle(color: Colors.white, fontSize: 13)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Sello Oficial de Verificación
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF22C55E).withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.verified_user_rounded, color: Color(0xFF22C55E), size: 24),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Documento Escolar Oficial y Válido', style: TextStyle(color: Color(0xFF22C55E), fontWeight: FontWeight.bold, fontSize: 12.5)),
                              Text(
                                fecha.isNotEmpty ? 'Publicado el $fecha con firma digital de preceptoría.' : 'Verificado institucionalmente.',
                                style: const TextStyle(color: Colors.white60, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SchoolTheme.royalBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cerrar'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showHistoricBulletinModal({
    required BuildContext context,
    required String anio,
    required String curso,
    required Map<String, dynamic> alumno,
    required List<dynamic> materias,
    required String promedio,
    required String observaciones,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                SchoolTheme.safeBottomPadding(context, extra: 24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade600,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.history_edu_rounded, color: Colors.amberAccent, size: 36),
                        const SizedBox(height: 8),
                        const Text(
                          'ARCHIVO ACADÉMICO HISTÓRICO',
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Boletín Completo del Ciclo Lectivo $anio',
                          style: const TextStyle(color: Colors.amberAccent, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Curso cursado: $curso', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                            Text('Promedio anual: $promedio', style: const TextStyle(color: Color(0xFF22C55E), fontWeight: FontWeight.bold, fontSize: 13)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Materias Cursadas y Aprobadas', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 10),

                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: materias.map((m) {
                        final nom = m['nombre'] ?? m['materia_nombre'] ?? 'Materia';
                        final nota = m['nota_final'] ?? m['promedio'] ?? 8.0;
                        final cond = m['condicion'] ?? 'Aprobado';

                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.06))),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(nom, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
                              ),
                              Row(
                                children: [
                                  Text(
                                    cond,
                                    style: const TextStyle(color: Color(0xFF22C55E), fontSize: 12, fontWeight: FontWeight.w500),
                                  ),
                                  const SizedBox(width: 14),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: _getGradeColor(nota).withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      nota.toString(),
                                      style: TextStyle(
                                        color: _getGradeColor(nota),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  if (observaciones.trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text('Observaciones del acta: "$observaciones"', style: const TextStyle(color: Colors.white70, fontSize: 12, fontStyle: FontStyle.italic)),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SchoolTheme.royalBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Volver'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
