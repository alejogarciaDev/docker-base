import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../core/api/api_client.dart';
import '../drive/file_preview_screen.dart';
import '../../core/theme/school_theme.dart';

class ProfesorEntregaReviewScreen extends StatefulWidget {
  final dynamic task;
  final Map<String, dynamic> studentData;

  const ProfesorEntregaReviewScreen({
    super.key,
    required this.task,
    required this.studentData,
  });

  @override
  State<ProfesorEntregaReviewScreen> createState() => _ProfesorEntregaReviewScreenState();
}

class _ProfesorEntregaReviewScreenState extends State<ProfesorEntregaReviewScreen> {
  late Map<String, dynamic> _student;
  int? _entregaId;
  bool _isLoadingComments = false;
  List<dynamic> _privateComments = [];
  final TextEditingController _commentCtrl = TextEditingController();
  final TextEditingController _gradeCtrl = TextEditingController();
  final TextEditingController _feedbackCtrl = TextEditingController();
  bool _isSubmittingGrade = false;

  @override
  void initState() {
    super.initState();
    _student = Map<String, dynamic>.from(widget.studentData);
    _entregaId = _student['entrega_id'];

    if (_student['nota'] != null) {
      final n = _student['nota'];
      _gradeCtrl.text = (n is num && n % 1 == 0) ? n.toInt().toString() : n.toString();
    }
    if (_student['feedback'] != null) {
      _feedbackCtrl.text = _student['feedback'].toString();
    }

    _loadPrivateComments();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _gradeCtrl.dispose();
    _feedbackCtrl.dispose();
    super.dispose();
  }

  Future<void> _ensureEntregaExists() async {
    if (_entregaId != null) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final taskId = widget.task['id'];
    final alumnoId = _student['alumno_id'];

    try {
      final res = await ApiClient.postSchoolData(
        apiUrl,
        '/campus/tareas/$taskId/alumnos/$alumnoId/entrega',
        {},
        token,
      );
      if (res['id'] != null) {
        setState(() {
          _entregaId = res['id'];
          _student['entrega_id'] = res['id'];
        });
      }
    } catch (e) {
      debugPrint('Error creating entrega record: $e');
    }
  }

  Future<void> _loadPrivateComments() async {
    if (_entregaId == null) return;

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    setState(() => _isLoadingComments = true);
    try {
      final comms = await ApiClient.getSchoolData(apiUrl, '/campus/entregas/$_entregaId/comentarios', token);
      if (mounted) {
        setState(() {
          _privateComments = comms;
          _isLoadingComments = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingComments = false);
    }
  }

  Future<void> _sendPrivateComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) return;

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    try {
      await _ensureEntregaExists();
      if (_entregaId == null) {
        throw Exception('No se pudo inicializar la conversación con el alumno.');
      }

      await ApiClient.postSchoolData(
        apiUrl,
        '/campus/entregas/$_entregaId/comentarios',
        {'mensaje': text},
        token,
      );
      _commentCtrl.clear();
      _loadPrivateComments();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al enviar comentario: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _submitGrade() async {
    final gradeText = _gradeCtrl.text.trim();
    final gradeVal = double.tryParse(gradeText);
    if (gradeVal == null || gradeVal < 0 || gradeVal > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa una calificación válida entre 0 y 100')),
      );
      return;
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    setState(() => _isSubmittingGrade = true);
    try {
      await _ensureEntregaExists();
      if (_entregaId == null) {
        throw Exception('No se pudo encontrar o registrar la entrega del alumno.');
      }

      await ApiClient.postSchoolData(
        apiUrl,
        '/campus/entregas/$_entregaId/calificar',
        {
          'nota': gradeVal,
          'feedback': _feedbackCtrl.text.trim(),
        },
        token,
      );

      setState(() {
        _student['calificado'] = true;
        _student['nota'] = gradeVal;
        _student['feedback'] = _feedbackCtrl.text.trim();
        _isSubmittingGrade = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ Calificación de ${_student['nombre']} guardada ($gradeText/100)'),
            backgroundColor: Colors.green.shade700,
          ),
        );
      }
    } catch (e) {
      setState(() => _isSubmittingGrade = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al calificar: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  void _openFilePreview(int archivoId, String filename) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FilePreviewScreen(
          fileName: filename,
          fileUrl: '$apiUrl/archivos/view/$archivoId',
          token: token,
        ),
      ),
    );
  }

  IconData _getFileIcon(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.stl') || lower.endsWith('.obj')) {
      return Icons.view_in_ar_rounded;
    }
    if (lower.endsWith('.png') || lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      return Icons.image_rounded;
    }
    if (lower.endsWith('.mp4') || lower.endsWith('.mov') || lower.endsWith('.mkv')) {
      return Icons.video_library_rounded;
    }
    if (lower.endsWith('.pdf')) {
      return Icons.picture_as_pdf_rounded;
    }
    if (lower.endsWith('.txt') || lower.endsWith('.py') || lower.endsWith('.dart') || lower.endsWith('.json')) {
      return Icons.code_rounded;
    }
    return Icons.insert_drive_file_rounded;
  }

  Color _getFileColor(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.stl') || lower.endsWith('.obj')) {
      return const Color(0xFF00B4D8);
    }
    if (lower.endsWith('.pdf')) {
      return const Color(0xFFE63946);
    }
    if (lower.endsWith('.mp4') || lower.endsWith('.mov')) {
      return const Color(0xFF8338EC);
    }
    if (lower.endsWith('.png') || lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      return const Color(0xFF2A9D8F);
    }
    return const Color(0xFF1967D2);
  }

  String _formatDate(dynamic dateVal) {
    if (dateVal == null) return '';
    try {
      final dt = DateTime.parse(dateVal.toString());
      final months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'];
      final hour = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      return '${dt.day} ${months[dt.month - 1]}, $hour:$min';
    } catch (_) {
      return dateVal.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final studentName = _student['nombre'] ?? 'Estudiante';
    final isDelivered = _student['entregado'] == true;
    final fileId = _student['archivo_id'];
    final fileName = _student['archivo_nombre'] ?? 'Archivo entregado';
    final deliveryComment = _student['comentario'] ?? '';
    final submissionDate = _formatDate(_student['fecha_entrega']);
    final isGraded = _student['calificado'] == true;
    final nota = _student['nota'];

    return Scaffold(
      backgroundColor: const Color(0xFF131314),
      appBar: AppBar(
        backgroundColor: const Color(0xFF131314),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: () {},
          ),
        ],
      ),
      body: Column(
        children: [
          // Scrollable Student Submission Review Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Student Header Row (Avatar, Name, Status Badge matching Image 1)
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFF1967D2),
                        child: Text(
                          studentName.isNotEmpty ? studentName[0].toUpperCase() : 'A',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              studentName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Text(
                                  isDelivered ? 'Entregada' : 'Sin entregar',
                                  style: TextStyle(
                                    color: isDelivered ? const Color(0xFF81C995) : Colors.orangeAccent,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (submissionDate.isNotEmpty) ...[
                                  Text(
                                    ' • $submissionDate',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (isGraded && nota != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1967D2).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF8AB4F8).withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            '$nota/100',
                            style: const TextStyle(
                              color: Color(0xFF8AB4F8),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 18),
                  const Divider(color: Colors.white12, thickness: 1),
                  const SizedBox(height: 14),

                  // 2. Attached Files Section (Image 1: Body.STL card)
                  const Text(
                    'Archivos adjuntos',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),

                  if (fileId != null) ...[
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E2024),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _openFilePreview(fileId, fileName),
                          child: Padding(
                            padding: const EdgeInsets.all(14.0),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: _getFileColor(fileName).withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      _getFileIcon(fileName),
                                      color: _getFileColor(fileName),
                                      size: 24,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        fileName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          const Icon(Icons.visibility_outlined, size: 13, color: Color(0xFF8AB4F8)),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Toca para visualizar',
                                            style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (deliveryComment.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E2024),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Nota del alumno: "$deliveryComment"',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13, fontStyle: FontStyle.italic),
                        ),
                      ),
                    ],
                  ] else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E2024),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.folder_open_rounded, size: 40, color: Colors.white.withValues(alpha: 0.3)),
                          const SizedBox(height: 8),
                          Text(
                            'No se subieron archivos adjuntos',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13.5),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 22),

                  // 3. Grading Section (Image 1: Calificación input + button)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E2024),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Calificación',
                          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            // Grade input box
                            Container(
                              width: 90,
                              height: 48,
                              decoration: BoxDecoration(
                                color: const Color(0xFF2A2D32),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.white24),
                              ),
                              child: TextField(
                                controller: _gradeCtrl,
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: '-',
                                  hintStyle: TextStyle(color: Colors.white38),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              '/ 100',
                              style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            const Spacer(),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1967D2),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: _isSubmittingGrade ? null : _submitGrade,
                              child: _isSubmittingGrade
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : Text(
                                      isGraded ? 'Actualizar' : 'Intro',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _feedbackCtrl,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'Devolución / Comentario sobre la calificación (opcional)...',
                            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12.5),
                            filled: true,
                            fillColor: const Color(0xFF2A2D32),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                          maxLines: 2,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 4. Private Comments Section (Image 1)
                  const Text(
                    'Comentarios privados',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),

                  if (_isLoadingComments)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12.0),
                      child: Center(child: CircularProgressIndicator(color: Color(0xFF1967D2))),
                    )
                  else if (_privateComments.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10.0),
                      child: Text(
                        'No hay comentarios privados con $studentName.',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _privateComments.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final c = _privateComments[idx];
                        final author = c['autor_nombre'] ?? 'Usuario';
                        final msg = c['mensaje'] ?? '';
                        final time = _formatDate(c['created_at']);

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E2024),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    author,
                                    style: const TextStyle(
                                      color: Color(0xFF8AB4F8),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (time.isNotEmpty)
                                    Text(
                                      time,
                                      style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                msg,
                                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                              ),
                            ],
                          ),
                        );
                      },
                    ),

                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),

          // 5. Bottom Private Comment Input Bar (Image 1: Pill input matching screenshot)
          Container(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 10,
              bottom: MediaQuery.of(context).viewInsets.bottom + SchoolTheme.safeBottomPadding(context, extra: 12),
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF1E2024),
              border: Border(top: BorderSide(color: Colors.white12)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A2D32),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: TextField(
                      controller: _commentCtrl,
                      style: const TextStyle(color: Colors.white, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'Agregar comentario para $studentName...',
                        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.send_rounded, color: Color(0xFF8AB4F8)),
                  onPressed: _sendPrivateComment,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
