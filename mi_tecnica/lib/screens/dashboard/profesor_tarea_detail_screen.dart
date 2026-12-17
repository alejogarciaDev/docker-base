import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../providers/auth_provider.dart';
import '../../core/api/api_client.dart';
import '../drive/file_preview_screen.dart';
import 'profesor_entrega_review_screen.dart';
import '../../core/theme/school_theme.dart';

class ProfesorTareaDetailScreen extends StatefulWidget {
  final dynamic task;
  final Map<String, dynamic> subject;

  const ProfesorTareaDetailScreen({
    super.key,
    required this.task,
    required this.subject,
  });

  @override
  State<ProfesorTareaDetailScreen> createState() => _ProfesorTareaDetailScreenState();
}

class _ProfesorTareaDetailScreenState extends State<ProfesorTareaDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Map<String, dynamic> _task;

  bool _isLoading = true;
  List<dynamic> _students = [];
  bool _acceptingDeliveries = true;

  // Class comments state
  List<dynamic> _classComments = [];
  bool _isLoadingClassComments = false;
  final TextEditingController _classCommentCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _task = Map<String, dynamic>.from(widget.task);
    _acceptingDeliveries = _task['activa'] != false;
    _loadAllData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _classCommentCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final taskId = _task['id'];

    try {
      final studentsData = await ApiClient.getSchoolData(apiUrl, '/campus/entregas/tarea/$taskId', token);
      if (mounted) {
        setState(() {
          _students = studentsData;
          _isLoading = false;
        });
      }
      _loadClassComments();
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadClassComments() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final materiaId = widget.subject['id'] ?? 1;

    setState(() => _isLoadingClassComments = true);
    try {
      final comms = await ApiClient.getSchoolData(apiUrl, '/campus/comunicados?materia_id=$materiaId', token);
      if (mounted) {
        setState(() {
          _classComments = comms;
          _isLoadingClassComments = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingClassComments = false);
    }
  }

  Future<void> _sendClassComment() async {
    final text = _classCommentCtrl.text.trim();
    if (text.isEmpty) return;

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final materiaId = widget.subject['id'] ?? 1;

    try {
      await ApiClient.postSchoolData(
        apiUrl,
        '/campus/comunicados',
        {
          'materia_id': materiaId,
          'mensaje': text,
        },
        token,
      );
      _classCommentCtrl.clear();
      _loadClassComments();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al comentar: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _toggleAcceptingDeliveries(bool value) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final taskId = _task['id'];

    setState(() => _acceptingDeliveries = value);

    try {
      await ApiClient.putSchoolData(
        apiUrl,
        '/campus/tareas/$taskId',
        {'activa': value},
        token,
      );
      setState(() {
        _task['activa'] = value;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(value ? 'Se reanudó la recepción de entregas' : 'Se cerraron las entregas para esta tarea'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      setState(() => _acceptingDeliveries = !value);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al actualizar: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  void _showEditTaskDialog() {
    final titleCtrl = TextEditingController(text: _task['titulo'] ?? '');
    final descCtrl = TextEditingController(text: _task['descripcion'] ?? '');
    int? attachedFileId = _task['archivo_id'];
    String? attachedFileName = _task['archivo_nombre'];
    bool isUploadingFile = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF1E2024),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + SchoolTheme.safeBottomPadding(ctx, extra: 20),
                left: 20,
                right: 20,
                top: 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(color: Colors.grey.shade600, borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text('Editar Instrucciones de Tarea', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    TextField(
                      controller: titleCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Título de la tarea',
                        labelStyle: const TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: const Color(0xFF2A2D32),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: descCtrl,
                      maxLines: 4,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Instrucciones / Descripción',
                        labelStyle: const TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: const Color(0xFF2A2D32),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (attachedFileName != null)
                      Row(
                        children: [
                          const Icon(Icons.attach_file, color: Color(0xFF8AB4F8)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(attachedFileName!, style: const TextStyle(color: Colors.white, fontSize: 13), overflow: TextOverflow.ellipsis),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.redAccent, size: 20),
                            onPressed: () => setDialogState(() {
                              attachedFileId = null;
                              attachedFileName = null;
                            }),
                          ),
                        ],
                      )
                    else
                      OutlinedButton.icon(
                        icon: isUploadingFile
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.upload_file, color: Color(0xFF8AB4F8), size: 18),
                        label: const Text('Adjuntar archivo de instrucciones', style: TextStyle(color: Colors.white)),
                        style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.white24)),
                        onPressed: isUploadingFile
                            ? null
                            : () async {
                                final auth = Provider.of<AuthProvider>(context, listen: false);
                                final apiUrl = auth.currentSchool?.apiUrl ?? '';
                                final token = auth.schoolToken ?? '';
                                final result = await FilePicker.platform.pickFiles();
                                if (result == null || result.files.single.path == null) return;
                                setDialogState(() => isUploadingFile = true);
                                try {
                                  final path = result.files.single.path!;
                                  final name = result.files.single.name;

                                  final request = http.MultipartRequest('POST', Uri.parse('$apiUrl/archivos/upload'));
                                  request.headers['Authorization'] = 'Bearer $token';
                                  request.files.add(await http.MultipartFile.fromPath('file', path));
                                  final res = await request.send();
                                  if (res.statusCode == 200 || res.statusCode == 201) {
                                    final resStr = await res.stream.bytesToString();
                                    final data = json.decode(resStr);
                                    setDialogState(() {
                                      attachedFileId = data['id'];
                                      attachedFileName = name;
                                      isUploadingFile = false;
                                    });
                                  } else {
                                    setDialogState(() => isUploadingFile = false);
                                  }
                                } catch (_) {
                                  setDialogState(() => isUploadingFile = false);
                                }
                              },
                      ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1967D2),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        ),
                        onPressed: () async {
                          final newTitle = titleCtrl.text.trim();
                          if (newTitle.isEmpty) return;

                          final auth = Provider.of<AuthProvider>(context, listen: false);
                          final apiUrl = auth.currentSchool?.apiUrl ?? '';
                          final token = auth.schoolToken ?? '';
                          final taskId = _task['id'];

                          try {
                            await ApiClient.putSchoolData(
                              apiUrl,
                              '/campus/tareas/$taskId',
                              {
                                'titulo': newTitle,
                                'descripcion': descCtrl.text.trim(),
                                if (attachedFileId != null) 'archivo_id': attachedFileId,
                              },
                              token,
                            );
                            if (!mounted) return;
                            setState(() {
                              _task['titulo'] = newTitle;
                              _task['descripcion'] = descCtrl.text.trim();
                              if (attachedFileId != null) {
                                _task['archivo_id'] = attachedFileId;
                                _task['archivo_nombre'] = attachedFileName;
                              }
                            });
                            Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('✓ Instrucciones actualizadas')),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                              );
                            }
                          }
                        },
                        child: const Text('Guardar cambios', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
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

  String _formatDueDate(dynamic dateVal) {
    if (dateVal == null) return 'Sin fecha límite';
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
    return Scaffold(
      backgroundColor: const Color(0xFF131314),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E2024),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Editar Instrucciones',
            onPressed: _showEditTaskDialog,
          ),
          IconButton(
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: () {},
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF8AB4F8),
          indicatorWeight: 3,
          labelColor: const Color(0xFF8AB4F8),
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.5),
          tabs: const [
            Tab(text: 'INSTRUCCIONES'),
            Tab(text: 'TRABAJO DE LOS ALUMNOS'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1967D2)))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildInstruccionesTab(),
                _buildTrabajoEstudiantesTab(),
              ],
            ),
    );
  }

  // ================= TAB 1: INSTRUCCIONES (Image 2) =================
  Widget _buildInstruccionesTab() {
    final title = _task['titulo'] ?? 'Tarea';
    final desc = _task['descripcion'] ?? '';
    final dueDateStr = _formatDueDate(_task['fecha_limite']);
    final archivoId = _task['archivo_id'];
    final filename = _task['archivo_nombre'] ?? 'Instrucciones adjuntas';

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Task Title
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 6),

          // Points & Due date
          if (_task['tipo'] == 'material')
            Container(
              margin: const EdgeInsets.only(top: 2, bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF8E24AA).withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFAB47BC).withValues(alpha: 0.45)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.menu_book_rounded, color: Color(0xFFCE93D8), size: 14),
                  SizedBox(width: 6),
                  Text(
                    'Material de Estudio y Consulta',
                    style: TextStyle(color: Color(0xFFCE93D8), fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Text(
                  '100 puntos',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13.5),
                ),
                const SizedBox(width: 12),
                Text(
                  '• $dueDateStr',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 13),
                ),
              ],
            ),
          const SizedBox(height: 16),

          const Divider(color: Colors.white12, thickness: 1),
          const SizedBox(height: 14),

          // Description / Instructions body
          if (desc.isNotEmpty) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: desc.toString().split('\n').map<Widget>((line) {
                final trimmed = line.trim();
                if (trimmed.startsWith('-')) {
                  return Padding(
                    padding: const EdgeInsets.only(left: 6.0, bottom: 4.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('•  ', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                        Expanded(
                          child: Text(
                            trimmed.substring(1).trim(),
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6.0),
                  child: Text(
                    line,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14, height: 1.4),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
          ],

          // Attached Instructions Material (if any)
          if (archivoId != null) ...[
            const Text(
              'Archivos adjuntos',
              style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1E2024),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1967D2).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Center(
                    child: Icon(Icons.insert_drive_file_rounded, color: Color(0xFF8AB4F8), size: 20),
                  ),
                ),
                title: Text(
                  filename,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                onTap: () => _openFilePreview(archivoId, filename),
              ),
            ),
            const SizedBox(height: 24),
          ],

          const Divider(color: Colors.white12, thickness: 1),
          const SizedBox(height: 14),

          // Class comments section (Image 2)
          Row(
            children: [
              const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF8AB4F8), size: 18),
              const SizedBox(width: 8),
              const Text(
                'Comentarios de clase',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_isLoadingClassComments)
            const Center(child: LinearProgressIndicator(color: Color(0xFF1967D2)))
          else if (_classComments.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Text(
                'No hay comentarios de clase todavía.',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _classComments.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                final c = _classComments[idx];
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E2024),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c['autor_nombre'] ?? 'Profesor',
                        style: const TextStyle(color: Color(0xFF8AB4F8), fontWeight: FontWeight.bold, fontSize: 12.5),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        c['mensaje'] ?? '',
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ],
                  ),
                );
              },
            ),

          const SizedBox(height: 14),

          // Add Class Comment Input (Pill input matching Image 2)
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF1E2024),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              children: [
                const SizedBox(width: 16),
                Expanded(
                  child: TextField(
                    controller: _classCommentCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: 'Agregar un comentario de clase...',
                      hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send_rounded, color: Color(0xFF8AB4F8), size: 20),
                  onPressed: _sendClassComment,
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
          SizedBox(height: 30 + MediaQuery.of(context).padding.bottom),
        ],
      ),
    );
  }

  // ================= TAB 2: TRABAJO DE LOS ALUMNOS (Image 3) =================
  Widget _buildTrabajoEstudiantesTab() {
    // Separate delivered vs assigned
    final deliveredList = _students.where((s) => s['entregado'] == true).toList();
    final assignedList = _students.where((s) => s['entregado'] != true).toList();

    return RefreshIndicator(
      onRefresh: _loadAllData,
      color: const Color(0xFF1967D2),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16.0, 14.0, 16.0, SchoolTheme.safeBottomPadding(context, extra: 36)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_task['tipo'] == 'material')
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF8E24AA).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFAB47BC).withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: Color(0xFFCE93D8), size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Este recurso es material de lectura y estudio para la clase. Los estudiantes tienen acceso al contenido y no requiere entregas de tareas ni calificaciones individuales.',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),

            // 1. Top Summary Counters (Image 3: "1 Entregadas" | "0 Asignadas")
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E2024),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          '${deliveredList.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Entregadas',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 44, color: Colors.white12),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          '${assignedList.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Asignadas',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 2. Toggle Switch Row: "Se aceptan entregas" (Image 3)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF1E2024),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        _acceptingDeliveries ? Icons.check_circle_rounded : Icons.pause_circle_filled_rounded,
                        color: _acceptingDeliveries ? Colors.greenAccent : Colors.orangeAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Se aceptan entregas',
                        style: TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  Switch(
                    value: _acceptingDeliveries,
                    activeColor: const Color(0xFF8AB4F8),
                    activeTrackColor: const Color(0xFF1967D2),
                    inactiveThumbColor: Colors.grey.shade400,
                    inactiveTrackColor: Colors.grey.shade800,
                    onChanged: _toggleAcceptingDeliveries,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // 3. Section: ENTREGADAS
            if (deliveredList.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
                child: Text(
                  'ENTREGADAS (${deliveredList.length})',
                  style: const TextStyle(
                    color: Color(0xFF8AB4F8),
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              ...deliveredList.map((student) => _buildStudentCard(student, isDelivered: true)),
              const SizedBox(height: 16),
            ],

            // 4. Section: ASIGNADAS
            Padding(
              padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
              child: Text(
                'ASIGNADAS (${assignedList.length})',
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            if (assignedList.isEmpty && deliveredList.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E2024),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Text(
                    '¡Todos los estudiantes entregaron esta tarea!',
                    style: TextStyle(color: Colors.white70, fontSize: 13.5),
                  ),
                ),
              )
            else if (_students.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E2024),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Text(
                    'No hay estudiantes registrados en este curso.',
                    style: TextStyle(color: Colors.white70, fontSize: 13.5),
                  ),
                ),
              )
            else
              ...assignedList.map((student) => _buildStudentCard(student, isDelivered: false)),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentCard(Map<String, dynamic> student, {required bool isDelivered}) {
    final name = student['nombre'] ?? 'Estudiante';
    final fileName = student['archivo_nombre'];
    final isGraded = student['calificado'] == true;
    final nota = student['nota'];

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2024),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ProfesorEntregaReviewScreen(
                  task: _task,
                  studentData: student,
                ),
              ),
            ).then((_) => _loadAllData());
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: isDelivered ? const Color(0xFF1967D2) : Colors.grey.shade700,
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'A',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      if (isDelivered && fileName != null) ...[
                        Row(
                          children: [
                            const Icon(Icons.attach_file_rounded, size: 13, color: Color(0xFF8AB4F8)),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                fileName,
                                style: const TextStyle(color: Color(0xFF8AB4F8), fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        Text(
                          isDelivered ? 'Entregada' : 'Sin entregar',
                          style: TextStyle(
                            color: isDelivered ? Colors.greenAccent : Colors.white.withValues(alpha: 0.5),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (isGraded && nota != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$nota/100',
                      style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  )
                else if (isDelivered)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Sin calificar',
                      style: TextStyle(color: Colors.amberAccent, fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                const SizedBox(width: 6),
                const Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
