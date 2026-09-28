import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/school_theme.dart';

class PreceptorBoletinesModal extends StatefulWidget {
  final int courseId;
  final String courseName;
  final String apiUrl;
  final String token;

  const PreceptorBoletinesModal({
    super.key,
    required this.courseId,
    required this.courseName,
    required this.apiUrl,
    required this.token,
  });

  static Future<void> show(
    BuildContext context, {
    required int courseId,
    required String courseName,
    required String apiUrl,
    required String token,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => PreceptorBoletinesModal(
        courseId: courseId,
        courseName: courseName,
        apiUrl: apiUrl,
        token: token,
      ),
    );
  }

  @override
  State<PreceptorBoletinesModal> createState() => _PreceptorBoletinesModalState();
}

class _PreceptorBoletinesModalState extends State<PreceptorBoletinesModal> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  String? _errorMessage;
  List<dynamic> _alumnosBoletines = [];

  // Variables for Trimester Grades Tab
  List<dynamic> _subjects = [];
  String _selectedPeriodo = '1° Trimestre';
  dynamic _selectedSubject;
  final Map<int, TextEditingController> _trimGradeControllers = {};
  bool _isSavingGrades = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadCourseBoletines();
  }

  @override
  void dispose() {
    _tabController.dispose();
    for (var c in _trimGradeControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCourseBoletines() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await ApiClient.getSchoolData(
        widget.apiUrl,
        '/boletines/curso/${widget.courseName}/alumnos',
        widget.token,
      );

      // Also fetch subjects for the course
      List<dynamic> materias = [];
      try {
        materias = await ApiClient.getSchoolData(
          widget.apiUrl,
          '/materias/',
          widget.token,
        );
        // Filter by course if applicable
        final filtered = materias.where((m) {
          final c = m['curso'] ?? m['curso_nombre'];
          return c == null || c == '' || c == widget.courseName;
        }).toList();
        materias = filtered.isNotEmpty ? filtered : materias;
      } catch (_) {}

      if (mounted) {
        setState(() {
          _alumnosBoletines = list;
          _subjects = materias;
          if (_subjects.isNotEmpty && _selectedSubject == null) {
            _selectedSubject = _subjects.first;
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _publishAllBulletins() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Row(
          children: [
            Icon(Icons.campaign_rounded, color: Color(0xFF22C55E)),
            SizedBox(width: 10),
            Text('Publicar Todos los Boletines', style: TextStyle(color: Colors.white, fontSize: 16)),
          ],
        ),
        content: Text(
          '¿Deseas publicar todos los boletines preparados del curso ${widget.courseName}?\n\nLos alumnos y sus familias podrán visualizar el boletín oficial de inmediato en la app.',
          style: const TextStyle(color: Colors.white70, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF22C55E),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Publicar a Todos'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final res = await ApiClient.postSchoolData(
          widget.apiUrl,
          '/boletines/curso/${widget.courseName}/publicar-todos',
          {},
          widget.token,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res['message'] ?? 'Boletines publicados con éxito.'),
              backgroundColor: const Color(0xFF22C55E),
            ),
          );
          _loadCourseBoletines();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error al publicar: $e'), backgroundColor: Colors.redAccent),
          );
        }
      }
    }
  }

  Future<void> _unpublishBulletin(int bulletinId) async {
    try {
      await ApiClient.postSchoolData(
        widget.apiUrl,
        '/boletines/$bulletinId/despublicar',
        {},
        widget.token,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Boletín devuelto a borrador.')),
        );
        _loadCourseBoletines();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  void _showBulletinEditorDialog(dynamic alumnoItem) async {
    final alumnoId = alumnoItem['alumno_id'] as int;
    final alumnoNombre = alumnoItem['alumno_nombre'] ?? 'Alumno';
    final alumnoDni = alumnoItem['alumno_dni'] ?? '';
    final existingObs = alumnoItem['observaciones'] ?? '';

    // Show loading dialog while fetching pre-calculated bulletin data
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => const Center(child: CircularProgressIndicator(color: SchoolTheme.electricCyan)),
    );

    Map<String, dynamic> generatedData = {};
    try {
      generatedData = await ApiClient.getSchoolMapData(
        widget.apiUrl,
        '/boletines/alumno/$alumnoId/generar',
        widget.token,
      );
    } catch (e) {
      debugPrint('Error generating bulletin: $e');
    }

    if (mounted) {
      Navigator.pop(context); // close loading
    }

    final materiasList = (generatedData['materias'] as List<dynamic>?) ?? [];
    final asistencias = (generatedData['asistencias'] as Map<String, dynamic>?) ?? {};
    final ausentes = asistencias['ausentes'] ?? 0;
    final tardes = asistencias['tardes'] ?? 0;

    final obsController = TextEditingController(text: existingObs);
    String selectedPeriodo = 'Ciclo Anual';

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setEditorState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E293B),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: [
                  const Icon(Icons.rate_review_rounded, color: SchoolTheme.electricCyan, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Preparar Boletín Oficial', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                        Text('$alumnoNombre • DNI: $alumnoDni', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: MediaQuery.of(context).size.width * 0.9,
                height: MediaQuery.of(context).size.height * 0.75,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Resumen de Asistencia
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            Column(
                              children: [
                                const Text('Inasistencias', style: TextStyle(color: Colors.white54, fontSize: 11)),
                                const SizedBox(height: 2),
                                Text('$ausentes ausencias', style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                              ],
                            ),
                            Container(width: 1, height: 26, color: Colors.white12),
                            Column(
                              children: [
                                const Text('Tardanzas', style: TextStyle(color: Colors.white54, fontSize: 11)),
                                const SizedBox(height: 2),
                                Text('$tardes tardes', style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                              ],
                            ),
                            Container(width: 1, height: 26, color: Colors.white12),
                            Column(
                              children: [
                                const Text('Estado', style: TextStyle(color: Colors.white54, fontSize: 11)),
                                const SizedBox(height: 2),
                                Text('Regular', style: const TextStyle(color: Color(0xFF22C55E), fontWeight: FontWeight.bold, fontSize: 13)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Periodo
                      Row(
                        children: [
                          const Text('Período del boletín: ', style: TextStyle(color: Colors.white70, fontSize: 12.5)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: selectedPeriodo,
                                  dropdownColor: const Color(0xFF1E293B),
                                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                                  items: ['1° Trimestre', '2° Trimestre', '3° Trimestre', 'Ciclo Anual']
                                      .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) setEditorState(() => selectedPeriodo = v);
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Vista previa de Materias y Calificaciones
                      const Text(
                        'Calificaciones Consolidadas:',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            // Encabezado
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.05),
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                              ),
                              child: const Row(
                                children: [
                                  Expanded(flex: 3, child: Text('Materia', style: TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.bold))),
                                  Expanded(child: Text('1°T', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold))),
                                  Expanded(child: Text('2°T', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold))),
                                  Expanded(child: Text('3°T', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold))),
                                  Expanded(child: Text('Final', textAlign: TextAlign.center, style: TextStyle(color: SchoolTheme.electricCyan, fontSize: 11, fontWeight: FontWeight.bold))),
                                ],
                              ),
                            ),
                            // Filas
                            if (materiasList.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(16.0),
                                child: Text('No hay materias registradas para este curso.', style: TextStyle(color: Colors.white38, fontSize: 12)),
                              )
                            else
                              ...materiasList.map((m) {
                                final nom = m['materia_nombre'] ?? 'Materia';
                                final notas = (m['notas'] as Map<String, dynamic>?) ?? {};
                                final n1 = notas['trimestre_1'];
                                final n2 = notas['trimestre_2'];
                                final n3 = notas['trimestre_3'];
                                final nf = notas['final'];

                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.04))),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: Text(nom, style: const TextStyle(color: Colors.white, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                                      ),
                                      Expanded(child: Text(n1 != null ? n1.toString() : '-', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12))),
                                      Expanded(child: Text(n2 != null ? n2.toString() : '-', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12))),
                                      Expanded(child: Text(n3 != null ? n3.toString() : '-', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12))),
                                      Expanded(child: Text(nf != null ? nf.toString() : '-', textAlign: TextAlign.center, style: const TextStyle(color: SchoolTheme.electricCyan, fontWeight: FontWeight.bold, fontSize: 12))),
                                    ],
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Observaciones del Preceptor
                      const Text(
                        'Observaciones del Preceptor (Personalizadas):',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Estas observaciones se imprimirán en el boletín oficial del alumno.',
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: obsController,
                        maxLines: 3,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Ej. Alumno con excelente desempeño y puntualidad durante todo el ciclo lectivo...',
                          hintStyle: const TextStyle(color: Colors.white30, fontSize: 12),
                          filled: true,
                          fillColor: const Color(0xFF0F172A),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.white60)),
                ),
                // Botón Guardar Borrador
                OutlinedButton.icon(
                  icon: const Icon(Icons.save_as_rounded, size: 16),
                  label: const Text('Guardar Borrador', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.amberAccent,
                    side: const BorderSide(color: Colors.amberAccent),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _saveBulletin(
                    alumnoId: alumnoId,
                    periodo: selectedPeriodo,
                    obs: obsController.text.trim(),
                    estado: 'borrador',
                    contenido: generatedData,
                    dialogCtx: dialogCtx,
                  ),
                ),
                // Botón Publicar Ahora
                ElevatedButton.icon(
                  icon: const Icon(Icons.send_rounded, size: 16),
                  label: const Text('Publicar Ahora', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF22C55E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _saveBulletin(
                    alumnoId: alumnoId,
                    periodo: selectedPeriodo,
                    obs: obsController.text.trim(),
                    estado: 'publicado',
                    contenido: generatedData,
                    dialogCtx: dialogCtx,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _saveBulletin({
    required int alumnoId,
    required String periodo,
    required String obs,
    required String estado,
    required Map<String, dynamic> contenido,
    required BuildContext dialogCtx,
  }) async {
    final payload = {
      'alumno_id': alumnoId,
      'curso': widget.courseName,
      'anio_lectivo': '2026',
      'periodo': periodo,
      'observaciones': obs,
      'estado': estado,
      'contenido': contenido,
    };

    try {
      await ApiClient.postSchoolData(
        widget.apiUrl,
        '/boletines/preparar',
        payload,
        widget.token,
      );

      if (mounted) {
        Navigator.pop(dialogCtx);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              estado == 'publicado'
                  ? 'Boletín publicado exitosamente. El alumno ya puede verlo.'
                  : 'Borrador de boletín guardado.',
            ),
            backgroundColor: estado == 'publicado' ? const Color(0xFF22C55E) : Colors.amber.shade800,
          ),
        );
        _loadCourseBoletines();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al guardar boletín: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Count stats
    int publicadosCount = 0;
    int borradorCount = 0;
    int sinPrepararCount = 0;

    for (var a in _alumnosBoletines) {
      final est = (a['estado'] ?? '').toString().toLowerCase();
      if (est == 'publicado') {
        publicadosCount++;
      } else if (est == 'borrador') {
        borradorCount++;
      } else {
        sinPrepararCount++;
      }
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollCtrl) {
        return Padding(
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
              const SizedBox(height: 14),

              // Encabezado
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: SchoolTheme.royalBlue.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.assignment_ind_rounded, color: SchoolTheme.electricCyan, size: 26),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gestión de Boletines - ${widget.courseName}',
                          style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const Text(
                          'Prepara observaciones y publica boletines para los alumnos.',
                          style: TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Barra de Pestañas: [ 1. Boletines Oficiales ] [ 2. Cargar Notas ]
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicatorColor: SchoolTheme.electricCyan,
                  indicatorSize: TabBarIndicatorSize.tab,
                  labelColor: SchoolTheme.electricCyan,
                  unselectedLabelColor: Colors.white60,
                  tabs: const [
                    Tab(icon: Icon(Icons.chrome_reader_mode_rounded, size: 18), text: 'Boletines'),
                    Tab(icon: Icon(Icons.format_list_numbered_rounded, size: 18), text: 'Notas Trimestrales'),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Contenido de las pestañas
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Pestaña 1: Boletines
                    _buildBoletinesTab(
                      scrollCtrl: scrollCtrl,
                      total: _alumnosBoletines.length,
                      publicados: publicadosCount,
                      borradores: borradorCount,
                      sinPreparar: sinPrepararCount,
                    ),

                    // Pestaña 2: Cargar Notas Trimestrales
                    _buildTrimesterGradesTab(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBoletinesTab({
    required ScrollController scrollCtrl,
    required int total,
    required int publicados,
    required int borradores,
    required int sinPreparar,
  }) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: SchoolTheme.electricCyan));
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 40),
            const SizedBox(height: 8),
            Text(_errorMessage!, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _loadCourseBoletines, child: const Text('Reintentar')),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Fila de Estadísticas y Botón Publicar a Todos
        Row(
          children: [
            _buildStatPill('Publicados', publicados, const Color(0xFF22C55E)),
            const SizedBox(width: 8),
            _buildStatPill('Borrador', borradores, Colors.amberAccent),
            const SizedBox(width: 8),
            _buildStatPill('Sin preparar', sinPreparar, Colors.grey),
          ],
        ),
        const SizedBox(height: 12),

        // Botón Publicar a Todos
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            icon: const Icon(Icons.campaign_rounded, size: 18),
            label: const Text('Publicar Todos los Boletines Preparados', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF22C55E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            onPressed: borradores > 0 ? _publishAllBulletins : null,
          ),
        ),
        const SizedBox(height: 14),

        // Lista de Alumnos del Curso
        Expanded(
          child: _alumnosBoletines.isEmpty
              ? const Center(
                  child: Text(
                    'No se encontraron alumnos en este curso.',
                    style: TextStyle(color: Colors.white54),
                  ),
                )
              : ListView.separated(
                  controller: scrollCtrl,
                  itemCount: _alumnosBoletines.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final item = _alumnosBoletines[idx];
                    final nom = item['alumno_nombre'] ?? 'Alumno';
                    final dni = item['alumno_dni'] ?? '';
                    final estado = (item['estado'] ?? 'sin_preparar').toString().toLowerCase();
                    final boletinId = item['boletin_id'] as int?;

                    Color statusColor = Colors.grey;
                    String statusLabel = 'Sin preparar';
                    IconData statusIcon = Icons.help_outline_rounded;

                    if (estado == 'publicado') {
                      statusColor = const Color(0xFF22C55E);
                      statusLabel = 'Publicado';
                      statusIcon = Icons.verified_rounded;
                    } else if (estado == 'borrador') {
                      statusColor = Colors.amberAccent;
                      statusLabel = 'Borrador';
                      statusIcon = Icons.edit_note_rounded;
                    }

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: estado == 'publicado'
                              ? const Color(0xFF22C55E).withOpacity(0.3)
                              : Colors.white12,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: SchoolTheme.royalBlue,
                            child: Text(
                              nom.isNotEmpty ? nom[0].toUpperCase() : 'A',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  nom,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    if (dni.isNotEmpty)
                                      Text('DNI: $dni • ', style: const TextStyle(color: Colors.white38, fontSize: 11)),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: statusColor.withOpacity(0.18),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(statusIcon, size: 11, color: statusColor),
                                          const SizedBox(width: 3),
                                          Text(
                                            statusLabel,
                                            style: TextStyle(color: statusColor, fontSize: 10.5, fontWeight: FontWeight.bold),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Botón Preparar / Editar
                          ElevatedButton.icon(
                            icon: Icon(
                              estado == 'publicado' ? Icons.visibility_rounded : Icons.edit_rounded,
                              size: 15,
                            ),
                            label: Text(
                              estado == 'publicado' ? 'Revisar' : 'Preparar',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: estado == 'publicado'
                                  ? const Color(0xFF0F172A)
                                  : SchoolTheme.electricBlue,
                              foregroundColor: estado == 'publicado'
                                  ? SchoolTheme.electricCyan
                                  : Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () => _showBulletinEditorDialog(item),
                          ),

                          // Si está publicado, botón de despublicar
                          if (estado == 'publicado' && boletinId != null) ...[
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(Icons.undo_rounded, size: 18, color: Colors.amberAccent),
                              tooltip: 'Despublicar a borrador',
                              onPressed: () => _unpublishBulletin(boletinId),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildStatPill(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Text(
              count.toString(),
              style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              label,
              style: const TextStyle(color: Colors.white60, fontSize: 10.5),
            ),
          ],
        ),
      ),
    );
  }

  // --- PESTAÑA 2: CARGAR NOTAS TRIMESTRALES DIRECTAMENTE ---

  Widget _buildTrimesterGradesTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Selectores: Periodo y Materia
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedPeriodo,
                      dropdownColor: const Color(0xFF1E293B),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      isExpanded: true,
                      items: ['1° Trimestre', '2° Trimestre', '3° Trimestre']
                          .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedPeriodo = v);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<dynamic>(
                      value: _selectedSubject,
                      dropdownColor: const Color(0xFF1E293B),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      isExpanded: true,
                      hint: const Text('Materia', style: TextStyle(color: Colors.white60)),
                      items: _subjects.map<DropdownMenuItem<dynamic>>((m) {
                        return DropdownMenuItem<dynamic>(
                          value: m,
                          child: Text(
                            m['nombre'] ?? 'Materia',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (v) {
                        setState(() => _selectedSubject = v);
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Lista de Alumnos para Carga Trimestral
          const Text(
            'Ingresar Calificación Trimestral:',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),

          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _alumnosBoletines.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final item = _alumnosBoletines[idx];
              final alumnoId = item['alumno_id'] as int;
              final nom = item['alumno_nombre'] ?? 'Alumno';
              _trimGradeControllers.putIfAbsent(alumnoId, () => TextEditingController());

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(nom, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
                    ),
                    SizedBox(
                      width: 60,
                      height: 40,
                      child: TextField(
                        controller: _trimGradeControllers[alumnoId],
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: '-',
                          hintStyle: const TextStyle(color: Colors.white30),
                          filled: true,
                          fillColor: const Color(0xFF0F172A),
                          contentPadding: const EdgeInsets.symmetric(vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),

          // Botón Guardar Notas Trimestrales
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: _isSavingGrades
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.save_rounded, size: 18),
              label: Text(_isSavingGrades ? 'Guardando...' : 'Guardar Calificaciones Trimestrales'),
              style: ElevatedButton.styleFrom(
                backgroundColor: SchoolTheme.royalBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _isSavingGrades ? null : _saveTrimesterGrades,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveTrimesterGrades() async {
    if (_selectedSubject == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor selecciona una materia.')),
      );
      return;
    }

    final materiaId = _selectedSubject['id'];
    setState(() => _isSavingGrades = true);

    int saved = 0;
    for (var entry in _trimGradeControllers.entries) {
      final textVal = entry.value.text.trim().replaceAll(',', '.');
      if (textVal.isNotEmpty) {
        final val = double.tryParse(textVal);
        if (val != null) {
          try {
            await ApiClient.postSchoolData(
              widget.apiUrl,
              '/calificaciones/cargar',
              {
                'alumno_id': entry.key,
                'materia_id': materiaId,
                'periodo': _selectedPeriodo,
                'nota': val,
              },
              widget.token,
            );
            saved++;
          } catch (_) {}
        }
      }
    }

    setState(() => _isSavingGrades = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Se guardaron $saved calificaciones exitosamente.'),
          backgroundColor: const Color(0xFF22C55E),
        ),
      );
      _loadCourseBoletines();
    }
  }
}
