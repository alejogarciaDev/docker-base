import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/school_theme.dart';

class ProfesorEvaluacionesModal extends StatefulWidget {
  final int materiaId;
  final String materiaNombre;
  final String curso;
  final String apiUrl;
  final String token;

  const ProfesorEvaluacionesModal({
    super.key,
    required this.materiaId,
    required this.materiaNombre,
    required this.curso,
    required this.apiUrl,
    required this.token,
  });

  static Future<void> show(
    BuildContext context, {
    required int materiaId,
    required String materiaNombre,
    required String curso,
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
      builder: (ctx) => ProfesorEvaluacionesModal(
        materiaId: materiaId,
        materiaNombre: materiaNombre,
        curso: curso,
        apiUrl: apiUrl,
        token: token,
      ),
    );
  }

  @override
  State<ProfesorEvaluacionesModal> createState() => _ProfesorEvaluacionesModalState();
}

class _ProfesorEvaluacionesModalState extends State<ProfesorEvaluacionesModal> {
  bool _isLoading = true;
  String? _errorMessage;
  List<dynamic> _evaluaciones = [];
  List<dynamic> _alumnosCurso = [];
  final Map<int, bool> _expandedEvaluations = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final evals = await ApiClient.getSchoolData(
        widget.apiUrl,
        '/calificaciones/evaluaciones/materia/${widget.materiaId}',
        widget.token,
      );

      // Load students of this course
      List<dynamic> students = [];
      try {
        if (widget.curso.isNotEmpty && widget.curso != 'Materias Generales') {
          students = await ApiClient.getSchoolData(
            widget.apiUrl,
            '/asistencias/curso/${widget.curso}',
            widget.token,
          );
        }
      } catch (_) {}

      if (students.isEmpty) {
        try {
          final allAlumnos = await ApiClient.getSchoolData(
            widget.apiUrl,
            '/alumnos/',
            widget.token,
          );
          students = allAlumnos;
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _evaluaciones = evals;
          _alumnosCurso = students;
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

  void _showCreateOrEditEvaluationDialog({Map<String, dynamic>? existingEval}) {
    final isEditing = existingEval != null;
    final titleCtrl = TextEditingController(text: existingEval != null ? existingEval['titulo'] : '');
    final descCtrl = TextEditingController(text: existingEval != null ? (existingEval['descripcion'] ?? '') : '');

    DateTime selectedDate = DateTime.now();
    if (existingEval != null && existingEval['fecha'] != null) {
      try {
        selectedDate = DateTime.parse(existingEval['fecha']);
      } catch (_) {}
    }

    String selectedTipo = existingEval != null ? (existingEval['tipo'] ?? 'Prueba') : 'Prueba';
    String selectedPeriodo = existingEval != null ? (existingEval['periodo'] ?? '1° Trimestre') : '1° Trimestre';

    // Map of student grades: alumno_id -> { 'nota': TextEditingController, 'obs': TextEditingController }
    final Map<int, TextEditingController> gradeControllers = {};
    final Map<int, TextEditingController> obsControllers = {};

    // Populate with existing grades if editing
    if (existingEval != null && existingEval['notas'] is List) {
      for (var n in existingEval['notas']) {
        final aId = n['alumno_id'] as int?;
        if (aId != null) {
          gradeControllers[aId] = TextEditingController(text: n['nota'] != null ? n['nota'].toString() : '');
          obsControllers[aId] = TextEditingController(text: n['observacion'] ?? '');
        }
      }
    }

    // Ensure all course students have controllers
    for (var s in _alumnosCurso) {
      final sId = s['id'] ?? s['alumno_id'];
      if (sId is int) {
        gradeControllers.putIfAbsent(sId, () => TextEditingController());
        obsControllers.putIfAbsent(sId, () => TextEditingController());
      }
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final dateStr = '${selectedDate.year.toString().padLeft(4, '0')}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}';
            final displayDateStr = '${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.year}';

            return AlertDialog(
              backgroundColor: const Color(0xFF1E293B),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: SchoolTheme.electricBlue.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isEditing ? Icons.edit_note_rounded : Icons.add_chart_rounded,
                      color: SchoolTheme.electricCyan,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isEditing ? 'Editar Evaluación' : 'Nueva Prueba / Evaluación',
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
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
                      // Título
                      TextField(
                        controller: titleCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Título de la prueba / examen *',
                          labelStyle: const TextStyle(color: Colors.white70),
                          hintText: 'Ej. Evaluación Parcial 1: Cinemática',
                          hintStyle: const TextStyle(color: Colors.white30),
                          filled: true,
                          fillColor: const Color(0xFF0F172A),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Fila Fecha y Tipo
                      Row(
                        children: [
                          // Selector de Fecha
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: selectedDate,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2030),
                                  builder: (c, child) {
                                    return Theme(
                                      data: ThemeData.dark().copyWith(
                                        colorScheme: const ColorScheme.dark(
                                          primary: SchoolTheme.electricBlue,
                                          onPrimary: Colors.white,
                                          surface: Color(0xFF1E293B),
                                          onSurface: Colors.white,
                                        ),
                                      ),
                                      child: child!,
                                    );
                                  },
                                );
                                if (picked != null) {
                                  setDialogState(() => selectedDate = picked);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F172A),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.calendar_today_rounded, size: 16, color: SchoolTheme.electricCyan),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('Fecha', style: TextStyle(color: Colors.white54, fontSize: 10)),
                                          Text(displayDateStr, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),

                          // Dropdown Tipo
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: selectedTipo,
                                  dropdownColor: const Color(0xFF1E293B),
                                  style: const TextStyle(color: Colors.white, fontSize: 13),
                                  isExpanded: true,
                                  items: ['Prueba', 'Examen', 'Evaluación Práctica', 'Lección Oral', 'Recuperatorio', 'Trabajo Práctico']
                                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) setDialogState(() => selectedTipo = v);
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Periodo Trimestral
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: selectedPeriodo,
                            dropdownColor: const Color(0xFF1E293B),
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                            isExpanded: true,
                            items: ['1° Trimestre', '2° Trimestre', '3° Trimestre']
                                .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setDialogState(() => selectedPeriodo = v);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Descripción / Temas Evaluados
                      TextField(
                        controller: descCtrl,
                        maxLines: 2,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          labelText: 'Temas evaluados / Observación (opcional)',
                          labelStyle: const TextStyle(color: Colors.white70),
                          filled: true,
                          fillColor: const Color(0xFF0F172A),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Cabecera de Alumnos y Carga de Notas
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Notas de los Alumnos',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          Text(
                            '${_alumnosCurso.length} alumno(s)',
                            style: const TextStyle(color: SchoolTheme.electricCyan, fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Ingresa la nota (1 al 10) para cada estudiante que rindió:',
                        style: TextStyle(color: Colors.white54, fontSize: 11.5),
                      ),
                      const SizedBox(height: 10),

                      // Botones de relleno rápido
                      Row(
                        children: [
                          const Text('Atajos: ', style: TextStyle(color: Colors.white38, fontSize: 11)),
                          _buildQuickFillButton('7', () {
                            setDialogState(() {
                              for (var ctrl in gradeControllers.values) {
                                if (ctrl.text.isEmpty) ctrl.text = '7';
                              }
                            });
                          }),
                          const SizedBox(width: 6),
                          _buildQuickFillButton('8', () {
                            setDialogState(() {
                              for (var ctrl in gradeControllers.values) {
                                if (ctrl.text.isEmpty) ctrl.text = '8';
                              }
                            });
                          }),
                          const SizedBox(width: 6),
                          _buildQuickFillButton('10', () {
                            setDialogState(() {
                              for (var ctrl in gradeControllers.values) {
                                if (ctrl.text.isEmpty) ctrl.text = '10';
                              }
                            });
                          }),
                          const Spacer(),
                          TextButton(
                            style: TextButton.styleFrom(padding: EdgeInsets.zero),
                            onPressed: () {
                              setDialogState(() {
                                for (var ctrl in gradeControllers.values) {
                                  ctrl.clear();
                                }
                              });
                            },
                            child: const Text('Limpiar', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Lista de Alumnos con Input de Nota
                      if (_alumnosCurso.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Center(
                            child: Text(
                              'No se encontraron alumnos para este curso.',
                              style: TextStyle(color: Colors.white54, fontSize: 12),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _alumnosCurso.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            final s = _alumnosCurso[idx];
                            final sId = (s['id'] ?? s['alumno_id']) as int;
                            final sNom = s['alumno_nombre'] ?? '${s['nombre'] ?? ''} ${s['apellido'] ?? ''}'.trim();
                            final sDni = s['dni'] ?? s['alumno_dni'] ?? '';
                            final gradeCtrl = gradeControllers[sId]!;
                            final obsCtrl = obsControllers[sId]!;

                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white10),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: SchoolTheme.royalBlue,
                                    child: Text(
                                      sNom.isNotEmpty ? sNom[0].toUpperCase() : 'A',
                                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          sNom.isNotEmpty ? sNom : 'Alumno',
                                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (sDni.toString().isNotEmpty)
                                          Text('DNI: $sDni', style: const TextStyle(color: Colors.white38, fontSize: 11)),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),

                                  // Input Nota
                                  SizedBox(
                                    width: 65,
                                    height: 42,
                                    child: TextField(
                                      controller: gradeCtrl,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                                      decoration: InputDecoration(
                                        hintText: '-',
                                        hintStyle: const TextStyle(color: Colors.white30),
                                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                                        filled: true,
                                        fillColor: const Color(0xFF1E293B),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          borderSide: const BorderSide(color: SchoolTheme.electricBlue),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          borderSide: BorderSide(color: Colors.white.withOpacity(0.2)),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),

                                  // Botón Observación Alumno
                                  IconButton(
                                    icon: Icon(
                                      obsCtrl.text.isNotEmpty ? Icons.comment_rounded : Icons.add_comment_outlined,
                                      size: 18,
                                      color: obsCtrl.text.isNotEmpty ? SchoolTheme.electricCyan : Colors.white38,
                                    ),
                                    tooltip: 'Observación individual',
                                    onPressed: () {
                                      showDialog(
                                        context: context,
                                        builder: (c) => AlertDialog(
                                          backgroundColor: const Color(0xFF1E293B),
                                          title: Text('Observación: $sNom', style: const TextStyle(color: Colors.white, fontSize: 15)),
                                          content: TextField(
                                            controller: obsCtrl,
                                            style: const TextStyle(color: Colors.white),
                                            decoration: const InputDecoration(
                                              hintText: 'Ej. Muy buen planteo, rehacer punto 3',
                                              hintStyle: TextStyle(color: Colors.white30),
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () {
                                                Navigator.pop(c);
                                                setDialogState(() {});
                                              },
                                              child: const Text('Listo'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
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
                ElevatedButton.icon(
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(isEditing ? 'Actualizar' : 'Guardar Evaluación'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SchoolTheme.electricBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Por favor ingresa un título para la evaluación.')),
                      );
                      return;
                    }

                    // Build grades payload
                    final List<Map<String, dynamic>> notasPayload = [];
                    for (var entry in gradeControllers.entries) {
                      final valStr = entry.value.text.trim().replaceAll(',', '.');
                      if (valStr.isNotEmpty) {
                        final valNum = double.tryParse(valStr);
                        if (valNum != null && valNum >= 1 && valNum <= 10) {
                          notasPayload.add({
                            'alumno_id': entry.key,
                            'nota': valNum,
                            'observacion': obsControllers[entry.key]?.text.trim() ?? '',
                          });
                        }
                      }
                    }

                    final payload = {
                      'materia_id': widget.materiaId,
                      'titulo': titleCtrl.text.trim(),
                      'tipo': selectedTipo,
                      'fecha': dateStr,
                      'periodo': selectedPeriodo,
                      'descripcion': descCtrl.text.trim(),
                      'notas': notasPayload,
                    };

                    try {
                      if (isEditing) {
                        await ApiClient.putSchoolData(
                          widget.apiUrl,
                          '/calificaciones/evaluaciones/${existingEval['id']}',
                          payload,
                          widget.token,
                        );
                      } else {
                        await ApiClient.postSchoolData(
                          widget.apiUrl,
                          '/calificaciones/evaluaciones',
                          payload,
                          widget.token,
                        );
                      }

                      if (mounted) {
                        Navigator.pop(dialogCtx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isEditing
                                  ? 'Evaluación actualizada correctamente.'
                                  : 'Evaluación y notas guardadas con éxito.',
                            ),
                            backgroundColor: const Color(0xFF22C55E),
                          ),
                        );
                        _loadData();
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error al guardar: $e'), backgroundColor: Colors.redAccent),
                        );
                      }
                    }
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildQuickFillButton(String value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.white24),
        ),
        child: Text(
          value,
          style: const TextStyle(color: SchoolTheme.electricCyan, fontSize: 11, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Future<void> _deleteEvaluation(int evalId, String titulo) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Eliminar Evaluación', style: TextStyle(color: Colors.white)),
        content: Text('¿Seguro que deseas eliminar "$titulo" y todas sus notas cargadas?', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar', style: TextStyle(color: Colors.white60))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ApiClient.deleteSchoolData(
          widget.apiUrl,
          '/calificaciones/evaluaciones/$evalId',
          widget.token,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Evaluación eliminada.')),
          );
          _loadData();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error al eliminar: $e'), backgroundColor: Colors.redAccent),
          );
        }
      }
    }
  }

  Color _getGradeColor(dynamic grade) {
    if (grade == null) return Colors.grey;
    final numVal = double.tryParse(grade.toString()) ?? 0;
    if (numVal >= 7.0) return const Color(0xFF22C55E);
    if (numVal >= 4.0) return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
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
              const SizedBox(height: 16),

              // Encabezado
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: SchoolTheme.royalBlue.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.grading_rounded, color: SchoolTheme.electricCyan, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.materiaNombre,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${widget.curso} • Pruebas y Evaluaciones con Fecha',
                          style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Botón Principal: + Cargar Nueva Prueba
              ElevatedButton.icon(
                icon: const Icon(Icons.add_task_rounded, size: 20),
                label: const Text('Cargar Nueva Prueba / Evaluación', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: SchoolTheme.electricBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                ),
                onPressed: () => _showCreateOrEditEvaluationDialog(),
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white12, height: 1),
              const SizedBox(height: 12),

              // Subtítulo con Contador
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Historial de Evaluaciones con Fecha',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  Text(
                    '${_evaluaciones.length} cargada(s)',
                    style: const TextStyle(color: SchoolTheme.electricCyan, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Contenido / Lista
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: SchoolTheme.electricCyan))
                    : _errorMessage != null
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 40),
                                const SizedBox(height: 8),
                                Text(_errorMessage!, style: const TextStyle(color: Colors.white70)),
                                const SizedBox(height: 12),
                                ElevatedButton(onPressed: _loadData, child: const Text('Reintentar')),
                              ],
                            ),
                          )
                        : _evaluaciones.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.assignment_late_outlined, size: 54, color: Colors.white.withOpacity(0.2)),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'Aún no hay evaluaciones cargadas para esta materia.',
                                      style: TextStyle(color: Colors.white54, fontSize: 14),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Toca el botón arriba para registrar una prueba con fecha y notas de alumnos.',
                                      style: TextStyle(color: Colors.white30, fontSize: 12),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              )
                            : ListView.separated(
                                controller: scrollCtrl,
                                itemCount: _evaluaciones.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 12),
                                itemBuilder: (context, idx) {
                                  final ev = _evaluaciones[idx];
                                  final evId = ev['id'] as int;
                                  final isExpanded = _expandedEvaluations[evId] ?? false;

                                  final titulo = ev['titulo'] ?? 'Evaluación';
                                  final fecha = ev['fecha'] ?? '';
                                  final tipo = ev['tipo'] ?? 'Prueba';
                                  final periodo = ev['periodo'] ?? '1° Trimestre';
                                  final avg = ev['promedio'] ?? 0;
                                  final notas = (ev['notas'] as List<dynamic>?) ?? [];

                                  return Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1E293B),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: Colors.white12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        // Header de la Evaluación
                                        InkWell(
                                          borderRadius: BorderRadius.circular(16),
                                          onTap: () {
                                            setState(() {
                                              _expandedEvaluations[evId] = !isExpanded;
                                            });
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.all(14.0),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    // Fecha Pill
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: SchoolTheme.electricBlue.withOpacity(0.2),
                                                        borderRadius: BorderRadius.circular(8),
                                                      ),
                                                      child: Row(
                                                        children: [
                                                          const Icon(Icons.event_rounded, size: 13, color: SchoolTheme.electricCyan),
                                                          const SizedBox(width: 4),
                                                          Text(
                                                            fecha,
                                                            style: const TextStyle(
                                                              color: SchoolTheme.electricCyan,
                                                              fontSize: 11.5,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),

                                                    // Periodo Pill
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: Colors.amber.withOpacity(0.15),
                                                        borderRadius: BorderRadius.circular(8),
                                                      ),
                                                      child: Text(
                                                        periodo,
                                                        style: const TextStyle(
                                                          color: Colors.amberAccent,
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                    const Spacer(),

                                                    // Promedio de la prueba
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                      decoration: BoxDecoration(
                                                        color: _getGradeColor(avg).withOpacity(0.15),
                                                        borderRadius: BorderRadius.circular(8),
                                                        border: Border.all(color: _getGradeColor(avg).withOpacity(0.3)),
                                                      ),
                                                      child: Text(
                                                        'Prom: $avg',
                                                        style: TextStyle(
                                                          color: _getGradeColor(avg),
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 10),

                                                // Título
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        titulo,
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 15,
                                                          fontWeight: FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                    Icon(
                                                      isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                                                      color: Colors.white60,
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '$tipo • ${notas.length} alumnos calificados',
                                                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),

                                        // Contenido Desplegable (Notas de los alumnos)
                                        if (isExpanded) ...[
                                          const Divider(color: Colors.white12, height: 1),
                                          Padding(
                                            padding: const EdgeInsets.all(12.0),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'Calificaciones registradas:',
                                                  style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                                                ),
                                                const SizedBox(height: 8),
                                                if (notas.isEmpty)
                                                  const Text('No se registraron notas para esta evaluación.', style: TextStyle(color: Colors.white38, fontSize: 12))
                                                else
                                                  ...notas.map((n) {
                                                    final aNom = n['alumno_nombre'] ?? 'Alumno';
                                                    final aNota = n['nota'];
                                                    final aObs = n['observacion'] ?? '';

                                                    return Container(
                                                      margin: const EdgeInsets.only(bottom: 6),
                                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFF0F172A),
                                                        borderRadius: BorderRadius.circular(10),
                                                      ),
                                                      child: Row(
                                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                        children: [
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment: CrossAxisAlignment.start,
                                                              children: [
                                                                Text(aNom, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
                                                                if (aObs.toString().trim().isNotEmpty)
                                                                  Text('Obs: $aObs', style: const TextStyle(color: Colors.white38, fontSize: 11, fontStyle: FontStyle.italic)),
                                                              ],
                                                            ),
                                                          ),
                                                          Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                            decoration: BoxDecoration(
                                                              color: _getGradeColor(aNota).withOpacity(0.2),
                                                              borderRadius: BorderRadius.circular(6),
                                                            ),
                                                            child: Text(
                                                              aNota.toString(),
                                                              style: TextStyle(
                                                                color: _getGradeColor(aNota),
                                                                fontWeight: FontWeight.bold,
                                                                fontSize: 13,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                  }),
                                                const SizedBox(height: 10),

                                                // Botones de acción: Editar / Eliminar
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.end,
                                                  children: [
                                                    TextButton.icon(
                                                      icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Colors.redAccent),
                                                      label: const Text('Eliminar', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                                                      onPressed: () => _deleteEvaluation(evId, titulo),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    ElevatedButton.icon(
                                                      icon: const Icon(Icons.edit_rounded, size: 16),
                                                      label: const Text('Editar Notas', style: TextStyle(fontSize: 12)),
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: SchoolTheme.royalBlue,
                                                        foregroundColor: Colors.white,
                                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                      ),
                                                      onPressed: () => _showCreateOrEditEvaluationDialog(existingEval: ev),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                },
                              ),
              ),
            ],
          ),
        );
      },
    );
  }
}
