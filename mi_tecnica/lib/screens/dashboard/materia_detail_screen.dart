import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import '../../providers/auth_provider.dart';
import '../../core/api/api_client.dart';
import '../drive/file_preview_screen.dart';
import '../../widgets/classroom/classroom_theme.dart';
import 'actividad_detail_screen.dart';
import 'profesor_tarea_detail_screen.dart';
import 'profesor_evaluaciones_modal.dart';
import '../../core/theme/school_theme.dart';

class MateriaDetailScreen extends StatefulWidget {
  final Map<String, dynamic> subject;
  final bool isTeacher;
  const MateriaDetailScreen({super.key, required this.subject, required this.isTeacher});

  @override
  State<MateriaDetailScreen> createState() => _MateriaDetailScreenState();
}

class _MateriaDetailScreenState extends State<MateriaDetailScreen> {
  int _currentTabIndex = 0;
  bool _isLoading = false;
  List<dynamic> _tasks = [];
  List<dynamic> _announcements = [];
  List<dynamic> _alumnos = [];
  Map<int, List<dynamic>> _announcementComments = {};
  Map<int, bool> _announcementCommentsLoading = {};
  String? _errorMessage;
  String _selectedWorkFilter = 'todos'; // 'todos' | 'tarea' | 'material'

  final _newTaskFormKey = GlobalKey<FormState>();
  final _taskTitleController = TextEditingController();
  final _taskDescController = TextEditingController();
  DateTime? _selectedDueDate;
  TimeOfDay? _selectedTime;
  int? _attachedFileId;
  String? _attachedFileName;
  bool _isFileUploading = false;

  final _announcementController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadMateriaData();
  }

  @override
  void dispose() {
    _taskTitleController.dispose();
    _taskDescController.dispose();
    _announcementController.dispose();
    super.dispose();
  }

  Future<void> _loadMateriaData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final materiaId = widget.subject['id'] ?? 1;

    try {
      final taskData = await ApiClient.getSchoolData(apiUrl, '/campus/tareas?materia_id=$materiaId', token);
      final announcementData = await ApiClient.getSchoolData(apiUrl, '/campus/comunicados?materia_id=$materiaId', token);

      List<dynamic> alumnosData = [];
      try {
        alumnosData = await ApiClient.getSchoolData(apiUrl, '/alumnos/', token);
      } catch (_) {}

      setState(() {
        _tasks = taskData;
        _announcements = announcementData;
        _alumnos = alumnosData;
        _isLoading = false;
      });

      // Load comments for announcements
      for (var ann in announcementData) {
        if (ann['id'] is int) {
          _loadCommentsForAnnouncement(ann['id'] as int);
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadCommentsForAnnouncement(int comunicadoId) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    setState(() {
      _announcementCommentsLoading[comunicadoId] = true;
    });

    try {
      final comments = await ApiClient.getSchoolData(apiUrl, '/campus/comunicados/$comunicadoId/comentarios', token);
      setState(() {
        _announcementComments[comunicadoId] = comments;
        _announcementCommentsLoading[comunicadoId] = false;
      });
    } catch (e) {
      setState(() {
        _announcementCommentsLoading[comunicadoId] = false;
      });
    }
  }

  Future<void> _postCommentForAnnouncement(int comunicadoId, String text) async {
    if (text.trim().isEmpty) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    try {
      await ApiClient.postSchoolData(
        apiUrl,
        '/campus/comunicados/$comunicadoId/comentarios',
        {'mensaje': text.trim()},
        token,
      );
      _loadCommentsForAnnouncement(comunicadoId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al comentar: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<Map<String, dynamic>?> _pickAndUploadFile(String apiUrl, String token) async {
    try {
      final result = await FilePicker.platform.pickFiles();
      if (result == null || result.files.single.path == null) return null;

      final filePath = result.files.single.path!;
      final name = result.files.single.name;

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$apiUrl/archivos/upload'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath('file', filePath));

      final response = await request.send();
      if (response.statusCode == 200 || response.statusCode == 201) {
        final resStr = await response.stream.bytesToString();
        final Map<String, dynamic> data = json.decode(resStr);
        return {
          'id': data['id'],
          'name': name,
        };
      } else {
        throw Exception('Error del servidor: ${response.statusCode}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al subir archivo: $e'), backgroundColor: Colors.redAccent),
        );
      }
      return null;
    }
  }

  Future<void> _votePoll(int comunicadoId, int optionIndex) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    try {
      await ApiClient.postSchoolData(
        apiUrl,
        '/campus/comunicados/$comunicadoId/votar',
        {'opcion_id': optionIndex},
        token,
      );
      _loadMateriaData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al registrar voto: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  void _showCreateActivityModal(String apiUrl, String token) {
    _taskTitleController.clear();
    _taskDescController.clear();
    _selectedDueDate = null;
    _selectedTime = null;
    _attachedFileId = null;
    _attachedFileName = null;
    _isFileUploading = false;
    String selectedType = 'tarea'; // 'tarea' | 'material'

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
          builder: (context, setModalState) {
            final isTarea = selectedType == 'tarea';
            final primaryAccent = isTarea ? const Color(0xFF1967D2) : const Color(0xFF8E24AA);

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + SchoolTheme.safeBottomPadding(ctx, extra: 20),
                left: 20,
                right: 20,
                top: 14,
              ),
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.84,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Drag handle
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

                    // Header row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isTarea ? 'Nueva Tarea de Clase' : 'Nuevo Material de Estudio',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isTarea
                                  ? 'Publica una asignación evaluable con entregas'
                                  : 'Comparte lecturas, guías y recursos teóricos',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Type Selector Segmented Cards
                    Row(
                      children: [
                        // Option 1: Tarea
                        Expanded(
                          child: InkWell(
                            onTap: () => setModalState(() => selectedType = 'tarea'),
                            borderRadius: BorderRadius.circular(14),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                              decoration: BoxDecoration(
                                color: isTarea
                                    ? const Color(0xFF1967D2).withValues(alpha: 0.22)
                                    : const Color(0xFF2A2D32),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isTarea ? const Color(0xFF1967D2) : Colors.white12,
                                  width: isTarea ? 1.8 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: isTarea ? const Color(0xFF1967D2) : Colors.white12,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Center(
                                      child: Icon(Icons.assignment_rounded, color: Colors.white, size: 18),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Tarea',
                                          style: TextStyle(
                                            color: isTarea ? Colors.white : Colors.white70,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Text(
                                          'Con entrega y nota',
                                          style: TextStyle(
                                            color: Colors.white.withValues(alpha: 0.5),
                                            fontSize: 10.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isTarea)
                                    const Icon(Icons.check_circle_rounded, color: Color(0xFF8AB4F8), size: 18),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Option 2: Material
                        Expanded(
                          child: InkWell(
                            onTap: () => setModalState(() => selectedType = 'material'),
                            borderRadius: BorderRadius.circular(14),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                              decoration: BoxDecoration(
                                color: !isTarea
                                    ? const Color(0xFF8E24AA).withValues(alpha: 0.22)
                                    : const Color(0xFF2A2D32),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: !isTarea ? const Color(0xFFAB47BC) : Colors.white12,
                                  width: !isTarea ? 1.8 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: !isTarea ? const Color(0xFF8E24AA) : Colors.white12,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Center(
                                      child: Icon(Icons.menu_book_rounded, color: Colors.white, size: 18),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Material',
                                          style: TextStyle(
                                            color: !isTarea ? Colors.white : Colors.white70,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Text(
                                          'Lectura y recursos',
                                          style: TextStyle(
                                            color: Colors.white.withValues(alpha: 0.5),
                                            fontSize: 10.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!isTarea)
                                    const Icon(Icons.check_circle_rounded, color: Color(0xFFCE93D8), size: 18),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Scrollable form fields
                    Expanded(
                      child: Form(
                        key: _newTaskFormKey,
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Title field
                              TextFormField(
                                controller: _taskTitleController,
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                decoration: InputDecoration(
                                  labelText: isTarea ? 'Título de la tarea' : 'Título del material',
                                  labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14),
                                  hintText: isTarea
                                      ? 'ej. Trabajo Práctico #2: Fresadora'
                                      : 'ej. Guía de Lectura: Seguridad e Higiene',
                                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 13),
                                  prefixIcon: Icon(
                                    isTarea ? Icons.assignment_outlined : Icons.menu_book_outlined,
                                    color: primaryAccent,
                                    size: 20,
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFF26292E),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.white12)),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: primaryAccent, width: 1.5)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                ),
                                validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa un título' : null,
                              ),
                              const SizedBox(height: 14),

                              // Description field
                              TextFormField(
                                controller: _taskDescController,
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                                maxLines: 4,
                                decoration: InputDecoration(
                                  labelText: isTarea ? 'Instrucciones / Consignas' : 'Descripción o contenido teórico',
                                  labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14),
                                  hintText: isTarea
                                      ? 'Describe las actividades o ejercicios que deben realizar...'
                                      : 'Resume los puntos clave de los apuntes o lecturas...',
                                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 13),
                                  helperText: '💡 Puedes usar guiones "-" al inicio de cada línea para listar consignas.',
                                  helperStyle: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 11.5),
                                  prefixIcon: Padding(
                                    padding: const EdgeInsets.only(bottom: 50.0),
                                    child: Icon(Icons.notes_rounded, color: primaryAccent, size: 20),
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFF26292E),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.white12)),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: primaryAccent, width: 1.5)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                ),
                                validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa una descripción' : null,
                              ),
                              const SizedBox(height: 14),

                              // Due Date & Time (Only for Tareas)
                              if (isTarea) ...[
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Fecha y hora de entrega',
                                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                                    ),
                                    if (_selectedDueDate != null)
                                      TextButton(
                                        onPressed: () => setModalState(() {
                                          _selectedDueDate = null;
                                          _selectedTime = null;
                                        }),
                                        style: TextButton.styleFrom(
                                          padding: EdgeInsets.zero,
                                          minimumSize: const Size(50, 24),
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: const Text('Sin fecha límite', style: TextStyle(color: Colors.amberAccent, fontSize: 12)),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        onTap: () async {
                                          final now = DateTime.now();
                                          final picked = await showDatePicker(
                                            context: context,
                                            initialDate: _selectedDueDate ?? now.add(const Duration(days: 7)),
                                            firstDate: now,
                                            lastDate: now.add(const Duration(days: 365)),
                                          );
                                          if (picked != null) {
                                            setModalState(() => _selectedDueDate = picked);
                                          }
                                        },
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF26292E),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(
                                              color: _selectedDueDate != null ? const Color(0xFF1967D2) : Colors.white12,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(Icons.calendar_month_rounded, color: _selectedDueDate != null ? const Color(0xFF8AB4F8) : Colors.white60, size: 18),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  _selectedDueDate == null
                                                      ? 'Fecha límite'
                                                      : '${_selectedDueDate!.day}/${_selectedDueDate!.month}/${_selectedDueDate!.year}',
                                                  style: TextStyle(
                                                    color: _selectedDueDate != null ? Colors.white : Colors.white60,
                                                    fontSize: 13,
                                                    fontWeight: _selectedDueDate != null ? FontWeight.bold : FontWeight.normal,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: InkWell(
                                        onTap: () async {
                                          final picked = await showTimePicker(
                                            context: context,
                                            initialTime: _selectedTime ?? const TimeOfDay(hour: 23, minute: 59),
                                          );
                                          if (picked != null) {
                                            setModalState(() => _selectedTime = picked);
                                          }
                                        },
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF26292E),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(
                                              color: _selectedTime != null ? const Color(0xFF1967D2) : Colors.white12,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(Icons.access_time_rounded, color: _selectedTime != null ? const Color(0xFF8AB4F8) : Colors.white60, size: 18),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  _selectedTime == null ? 'Hora límite' : _selectedTime!.format(context),
                                                  style: TextStyle(
                                                    color: _selectedTime != null ? Colors.white : Colors.white60,
                                                    fontSize: 13,
                                                    fontWeight: _selectedTime != null ? FontWeight.bold : FontWeight.normal,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                              ],

                              // Attachment Section (PDF, 3D, Video, Image, Text)
                              const Text(
                                'Archivo o recurso adjunto',
                                style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),

                              if (_isFileUploading)
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF26292E),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: Colors.white12),
                                  ),
                                  child: const Row(
                                    children: [
                                      SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent)),
                                      SizedBox(width: 14),
                                      Text('Subiendo archivo al servidor...', style: TextStyle(color: Colors.white70, fontSize: 13)),
                                    ],
                                  ),
                                )
                              else if (_attachedFileId != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF26292E),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.5)),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.greenAccent.withValues(alpha: 0.15),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.attach_file_rounded, color: Colors.greenAccent, size: 18),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _attachedFileName ?? 'Archivo adjunto',
                                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 2),
                                            const Text(
                                              '✓ Listo para publicar',
                                              style: TextStyle(color: Colors.greenAccent, fontSize: 11),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                                        onPressed: () => setModalState(() {
                                          _attachedFileId = null;
                                          _attachedFileName = null;
                                        }),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                InkWell(
                                  onTap: () async {
                                    setModalState(() => _isFileUploading = true);
                                    final uploaded = await _pickAndUploadFile(apiUrl, token);
                                    setModalState(() {
                                      _isFileUploading = false;
                                      if (uploaded != null) {
                                        _attachedFileId = uploaded['id'];
                                        _attachedFileName = uploaded['name'];
                                      }
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF26292E),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: Colors.white24, style: BorderStyle.solid),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.cloud_upload_outlined, color: primaryAccent, size: 20),
                                        const SizedBox(width: 10),
                                        Text(
                                          isTarea ? 'Adjuntar archivo / consigna' : 'Adjuntar lectura, PDF o modelo 3D',
                                          style: TextStyle(color: primaryAccent, fontWeight: FontWeight.w600, fontSize: 13.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Submit CTA Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                          elevation: 3,
                        ),
                        icon: const Icon(Icons.publish_rounded, size: 19),
                        label: Text(
                          isTarea ? 'Publicar Tarea en Clase' : 'Publicar Material de Estudio',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        onPressed: _isFileUploading
                            ? null
                            : () async {
                                if (!_newTaskFormKey.currentState!.validate()) return;
                                try {
                                  String? isoLimit;
                                  if (isTarea && _selectedDueDate != null) {
                                    final hr = _selectedTime?.hour ?? 23;
                                    final min = _selectedTime?.minute ?? 59;
                                    final limitDate = DateTime(
                                      _selectedDueDate!.year,
                                      _selectedDueDate!.month,
                                      _selectedDueDate!.day,
                                      hr,
                                      min,
                                    );
                                    isoLimit = limitDate.toIso8601String();
                                  }

                                  await ApiClient.postSchoolData(
                                    apiUrl,
                                    '/campus/tareas',
                                    {
                                      'materia_id': widget.subject['id'] ?? 1,
                                      'titulo': _taskTitleController.text.trim(),
                                      'descripcion': _taskDescController.text.trim(),
                                      'tipo': selectedType,
                                      if (isoLimit != null) 'fecha_limite': isoLimit,
                                      if (_attachedFileId != null) 'archivo_id': _attachedFileId,
                                    },
                                    token,
                                  );

                                  if (mounted) {
                                    Navigator.pop(ctx);
                                    _taskTitleController.clear();
                                    _taskDescController.clear();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isTarea
                                              ? '✓ Tarea publicada con éxito'
                                              : '✓ Material de estudio compartido',
                                        ),
                                        backgroundColor: isTarea ? const Color(0xFF1967D2) : const Color(0xFF8E24AA),
                                      ),
                                    );
                                  }
                                  _loadMateriaData();
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                                    );
                                  }
                                }
                              },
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

  void _showNewAnnouncementDialog() {
    _announcementController.clear();
    String selectedPostType = 'anuncio'; // 'anuncio' | 'encuesta' | 'urgente'
    final pollQuestionController = TextEditingController();
    final List<TextEditingController> pollOptionControllers = [
      TextEditingController(),
      TextEditingController(),
    ];
    int? attachedAnnFileId;
    String? attachedAnnFileName;
    bool isAnnUploading = false;
    bool isPinned = false;

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final materiaId = widget.subject['id'] ?? 1;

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
          builder: (context, setModalState) {
            final isEncuesta = selectedPostType == 'encuesta';
            final isUrgente = selectedPostType == 'urgente';
            final Color typeColor = isEncuesta
                ? const Color(0xFF00897B)
                : (isUrgente ? const Color(0xFFD97706) : const Color(0xFF1967D2));

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + SchoolTheme.safeBottomPadding(ctx, extra: 20),
                left: 20,
                right: 20,
                top: 14,
              ),
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.80,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEncuesta
                                  ? 'Nueva Encuesta Interactiva'
                                  : (isUrgente ? 'Aviso Urgente / Importante' : 'Nuevo Anuncio para la Clase'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isEncuesta
                                  ? 'Crea un sondeo con votación para los alumnos'
                                  : (isUrgente ? 'Destacado con alta prioridad en el tablero' : 'Comparte novedades o consignas generales'),
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Post type selector chips
                    Row(
                      children: [
                        // Chip 1: Aviso
                        ChoiceChip(
                          selected: selectedPostType == 'anuncio',
                          label: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.campaign_outlined, size: 16, color: Colors.white),
                              SizedBox(width: 6),
                              Text('Aviso'),
                            ],
                          ),
                          selectedColor: const Color(0xFF1967D2),
                          backgroundColor: const Color(0xFF2A2D32),
                          labelStyle: const TextStyle(color: Colors.white, fontSize: 12.5),
                          onSelected: (_) => setModalState(() => selectedPostType = 'anuncio'),
                        ),
                        const SizedBox(width: 8),
                        // Chip 2: Encuesta
                        ChoiceChip(
                          selected: selectedPostType == 'encuesta',
                          label: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.poll_outlined, size: 16, color: Colors.white),
                              SizedBox(width: 6),
                              Text('Encuesta'),
                            ],
                          ),
                          selectedColor: const Color(0xFF00897B),
                          backgroundColor: const Color(0xFF2A2D32),
                          labelStyle: const TextStyle(color: Colors.white, fontSize: 12.5),
                          onSelected: (_) => setModalState(() => selectedPostType = 'encuesta'),
                        ),
                        const SizedBox(width: 8),
                        // Chip 3: Urgente
                        ChoiceChip(
                          selected: selectedPostType == 'urgente',
                          label: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.notification_important_outlined, size: 16, color: Colors.white),
                              SizedBox(width: 6),
                              Text('Urgente'),
                            ],
                          ),
                          selectedColor: const Color(0xFFD97706),
                          backgroundColor: const Color(0xFF2A2D32),
                          labelStyle: const TextStyle(color: Colors.white, fontSize: 12.5),
                          onSelected: (_) => setModalState(() => selectedPostType = 'urgente'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Scrollable content area
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isEncuesta) ...[
                              // Poll Question
                              TextField(
                                controller: pollQuestionController,
                                autofocus: true,
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                                decoration: InputDecoration(
                                  labelText: 'Pregunta de la encuesta',
                                  labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                                  hintText: 'ej. ¿Qué día prefieren la clase de repaso?',
                                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 12.5),
                                  prefixIcon: const Icon(Icons.help_outline_rounded, color: Color(0xFF00897B), size: 18),
                                  filled: true,
                                  fillColor: const Color(0xFF26292E),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF00897B))),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                ),
                              ),
                              const SizedBox(height: 16),

                              const Text(
                                'Opciones de respuesta:',
                                style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              const SizedBox(height: 8),

                              ...pollOptionControllers.asMap().entries.map((entry) {
                                final idx = entry.key;
                                final ctrl = entry.value;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8.0),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.radio_button_unchecked, color: Colors.white38, size: 18),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextField(
                                          controller: ctrl,
                                          style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                          decoration: InputDecoration(
                                            hintText: 'Opción ${idx + 1}',
                                            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 13),
                                            filled: true,
                                            fillColor: const Color(0xFF26292E),
                                            isDense: true,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                          ),
                                        ),
                                      ),
                                      if (pollOptionControllers.length > 2)
                                        IconButton(
                                          icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent, size: 18),
                                          onPressed: () => setModalState(() {
                                            pollOptionControllers.removeAt(idx);
                                          }),
                                        ),
                                    ],
                                  ),
                                );
                              }),

                              if (pollOptionControllers.length < 6)
                                TextButton.icon(
                                  icon: const Icon(Icons.add_rounded, size: 18, color: Color(0xFF00897B)),
                                  label: const Text('Agregar otra opción', style: TextStyle(color: Color(0xFF00897B), fontSize: 13)),
                                  onPressed: () => setModalState(() {
                                    pollOptionControllers.add(TextEditingController());
                                  }),
                                ),
                            ] else ...[
                              // Announcement / Urgent message
                              if (isUrgente)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFD97706).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.4)),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(Icons.warning_amber_rounded, color: Color(0xFFFBBF24), size: 20),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Este aviso aparecerá fijado con prioridad alta en el tablero del curso.',
                                          style: TextStyle(color: Colors.white, fontSize: 12.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                              TextField(
                                controller: _announcementController,
                                autofocus: true,
                                maxLines: 4,
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                                decoration: InputDecoration(
                                  hintText: isUrgente
                                      ? 'Escribe el aviso prioritario (ej. Fechas de examen, entrega de informes)...'
                                      : 'Anuncia algo a tu clase...',
                                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4)),
                                  filled: true,
                                  fillColor: const Color(0xFF26292E),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.white12)),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: typeColor, width: 1.5)),
                                  contentPadding: const EdgeInsets.all(14),
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Attachment button for announcements
                              if (isAnnUploading)
                                const LinearProgressIndicator(color: Colors.blueAccent)
                              else if (attachedAnnFileId != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF26292E),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.4)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.attach_file_rounded, color: Colors.greenAccent, size: 18),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          attachedAnnFileName ?? 'Archivo adjunto',
                                          style: const TextStyle(color: Colors.white, fontSize: 13),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.close, color: Colors.redAccent, size: 16),
                                        onPressed: () => setModalState(() {
                                          attachedAnnFileId = null;
                                          attachedAnnFileName = null;
                                        }),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.attach_file_rounded, size: 18),
                                  label: const Text('Adjuntar archivo o imagen', style: TextStyle(fontSize: 13)),
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: Colors.white24),
                                    foregroundColor: Colors.white70,
                                  ),
                                  onPressed: () async {
                                    setModalState(() => isAnnUploading = true);
                                    final up = await _pickAndUploadFile(apiUrl, token);
                                    setModalState(() {
                                      isAnnUploading = false;
                                      if (up != null) {
                                        attachedAnnFileId = up['id'];
                                        attachedAnnFileName = up['name'];
                                      }
                                    });
                                  },
                                ),
                              const SizedBox(height: 6),

                              // Switch fijar al inicio
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                activeColor: const Color(0xFFFBBF24),
                                title: const Text('Fijar al inicio del tablero', style: TextStyle(color: Colors.white, fontSize: 13)),
                                subtitle: const Text('Mantendrá este comunicado arriba de las publicaciones', style: TextStyle(color: Colors.white54, fontSize: 11)),
                                value: isPinned || isUrgente,
                                onChanged: isUrgente
                                    ? null
                                    : (val) => setModalState(() => isPinned = val),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // Submit CTA
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: typeColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        ),
                        icon: Icon(
                          isEncuesta ? Icons.how_to_vote_rounded : Icons.send_rounded,
                          size: 18,
                        ),
                        label: Text(
                          isEncuesta
                              ? 'Lanzar Encuesta'
                              : (isUrgente ? 'Publicar Aviso Importante' : 'Publicar Anuncio'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                        ),
                        onPressed: isAnnUploading
                            ? null
                            : () async {
                                if (isEncuesta) {
                                  final q = pollQuestionController.text.trim();
                                  if (q.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Ingresa la pregunta de la encuesta')),
                                    );
                                    return;
                                  }
                                  final validOpts = pollOptionControllers
                                      .map((c) => c.text.trim())
                                      .where((s) => s.isNotEmpty)
                                      .toList();
                                  if (validOpts.length < 2) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Ingresa al menos 2 opciones de votación')),
                                    );
                                    return;
                                  }

                                  Navigator.pop(ctx);
                                  await ApiClient.postSchoolData(
                                    apiUrl,
                                    '/campus/comunicados',
                                    {
                                      'materia_id': materiaId,
                                      'mensaje': q,
                                      'tipo': 'encuesta',
                                      'opciones': validOpts,
                                    },
                                    token,
                                  );
                                  _loadMateriaData();
                                } else {
                                  final msg = _announcementController.text.trim();
                                  if (msg.isEmpty) return;
                                  Navigator.pop(ctx);
                                  await ApiClient.postSchoolData(
                                    apiUrl,
                                    '/campus/comunicados',
                                    {
                                      'materia_id': materiaId,
                                      'mensaje': msg,
                                      'tipo': isUrgente ? 'urgente' : 'anuncio',
                                      'es_fijado': isPinned || isUrgente,
                                      if (attachedAnnFileId != null) 'archivo_id': attachedAnnFileId,
                                    },
                                    token,
                                  );
                                  _loadMateriaData();
                                }
                              },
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

  String _formatPostDate(dynamic dateVal) {
    if (dateVal == null) return '';
    try {
      final dt = DateTime.parse(dateVal.toString());
      final months = [
        'ene', 'feb', 'mar', 'abr', 'may', 'jun',
        'jul', 'ago', 'sept', 'oct', 'nov', 'dic'
      ];
      return '${dt.day} ${months[dt.month - 1]}';
    } catch (_) {
      return dateVal.toString().split('T').first;
    }
  }

  // --- STREAM FEED (NOVEDADES TAB) ---
  Widget _buildNovedadesTab() {
    final name = widget.subject['nombre'] ?? 'Materia';
    final curso = widget.subject['curso'] ?? widget.subject['curso_nombre'] ?? widget.subject['division'] ?? '2026';
    final int? subId = widget.subject['id'] is int ? widget.subject['id'] : null;
    final theme = ClassroomSubjectTheme.getThemeForSubject(name, subId);

    // Combine tasks and announcements for a Google Classroom unified stream
    final List<Map<String, dynamic>> streamItems = [];

    for (var t in _tasks) {
      streamItems.add({
        'type': 'task',
        'data': t,
        'date': t['created_at'] ?? DateTime.now().toIso8601String(),
      });
    }

    for (var a in _announcements) {
      streamItems.add({
        'type': 'announcement',
        'data': a,
        'date': a['created_at'] ?? DateTime.now().toIso8601String(),
      });
    }

    // Sort stream descending
    streamItems.sort((a, b) => b['date'].toString().compareTo(a['date'].toString()));

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Google Classroom Top Hero Banner (Image 2)
          Container(
            height: 135,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  offset: const Offset(0, 4),
                  blurRadius: 10,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: theme.gradientColors,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: ClassroomBannerPainter(themeType: theme.type),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(18.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          curso,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. "Nuevo anuncio" Pill Button (Image 2)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0B57D0),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                elevation: 0,
              ),
              icon: const Icon(Icons.edit_outlined, size: 19),
              label: const Text(
                'Nuevo anuncio',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
              ),
              onPressed: _showNewAnnouncementDialog,
            ),
          ),
          const SizedBox(height: 16),

          // 3. Stream Feed Cards (Image 2)
          if (streamItems.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              alignment: Alignment.center,
              child: Text(
                'Aún no hay anuncios ni actividades en este tablero.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
              ),
            )
          else
            ...streamItems.map((item) {
              if (item['type'] == 'task') {
                return _buildClassroomTaskFeedCard(item['data']);
              } else {
                return _buildClassroomAnnouncementFeedCard(item['data']);
              }
            }),
        ],
      ),
    );
  }

  // Task Feed Card matching Image 2
  Widget _buildClassroomTaskFeedCard(dynamic t) {
    final title = t['titulo'] ?? 'Tarea';
    final dateStr = _formatPostDate(t['created_at']);
    final bool isMaterial = (t['tipo'] == 'material');
    final limitStr = t['fecha_limite'] != null ? 'Entrega: ${_formatPostDate(t['fecha_limite'])}' : 'Sin fecha límite';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2024),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMaterial
              ? const Color(0xFFAB47BC).withValues(alpha: 0.3)
              : Colors.white12,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            offset: const Offset(0, 2),
            blurRadius: 6,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            if (widget.isTeacher) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ProfesorTareaDetailScreen(
                    task: t,
                    subject: widget.subject,
                  ),
                ),
              ).then((_) => _loadMateriaData());
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ActividadDetailScreen(
                    task: t,
                    subject: widget.subject,
                    isTeacher: false,
                  ),
                ),
              ).then((_) => _loadMateriaData());
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row with colored circle icon + Title & Date + 3 dots
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: isMaterial ? const Color(0xFF8E24AA) : const Color(0xFF1967D2),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          isMaterial ? Icons.menu_book_rounded : Icons.assignment_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isMaterial
                                      ? const Color(0xFF8E24AA).withValues(alpha: 0.25)
                                      : const Color(0xFF1967D2).withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isMaterial ? 'Material de estudio' : 'Tarea evaluable',
                                  style: TextStyle(
                                    color: isMaterial ? const Color(0xFFCE93D8) : const Color(0xFF8AB4F8),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isMaterial ? 'Material nuevo: $title' : 'Tarea nueva: $title',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isMaterial ? 'Publicado $dateStr' : '$limitStr • $dateStr',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert_rounded, color: Colors.white70, size: 20),
                      color: const Color(0xFF2A2D32),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      onSelected: (val) {
                        if (val == 'open') {
                          if (widget.isTeacher) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ProfesorTareaDetailScreen(
                                  task: t,
                                  subject: widget.subject,
                                ),
                              ),
                            ).then((_) => _loadMateriaData());
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ActividadDetailScreen(
                                  task: t,
                                  subject: widget.subject,
                                  isTeacher: false,
                                ),
                              ),
                            ).then((_) => _loadMateriaData());
                          }
                        }
                      },
                      itemBuilder: (ctx) => [
                        PopupMenuItem(
                          value: 'open',
                          child: Text(
                            isMaterial ? 'Ver material' : 'Ver actividad',
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 12),
                const Divider(color: Colors.white12, height: 1),
                const SizedBox(height: 10),

                // "Agregar un comentario de clase"
                Row(
                  children: [
                    const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF8AB4F8), size: 16),
                    const SizedBox(width: 8),
                    Text(
                      isMaterial ? 'Ver material y comentarios' : 'Agregar un comentario de clase',
                      style: const TextStyle(color: Color(0xFF8AB4F8), fontSize: 13),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Announcement Feed Card (Supports Anuncios, Encuestas Interactivas, Avisos Urgentes y Archivos Adjuntos)
  Widget _buildClassroomAnnouncementFeedCard(dynamic ann) {
    final annId = ann['id'] as int;
    final comments = _announcementComments[annId] ?? [];
    final commentsLoading = _announcementCommentsLoading[annId] ?? false;
    final textCommentController = TextEditingController();

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final myUserId = auth.currentUser?.id;

    final String tipo = (ann['tipo'] ?? 'anuncio').toString();
    final bool isEncuesta = tipo == 'encuesta';
    final bool isUrgente = tipo == 'urgente' || ann['es_fijado'] == true;
    final int? archivoId = ann['archivo_id'] is int ? ann['archivo_id'] : null;
    final String? archivoNombre = ann['archivo_nombre']?.toString();

    // Parse poll options
    final List<dynamic> options = (ann['opciones'] is List) ? (ann['opciones'] as List) : [];
    int totalVotes = 0;
    if (isEncuesta) {
      for (var opt in options) {
        if (opt is Map && opt['votes'] is List) {
          totalVotes += (opt['votes'] as List).length;
        }
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2024),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isUrgente
              ? const Color(0xFFD97706).withValues(alpha: 0.6)
              : (isEncuesta ? const Color(0xFF00897B).withValues(alpha: 0.4) : Colors.white12),
          width: isUrgente ? 1.5 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top author row
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: isEncuesta
                      ? const Color(0xFF00897B).withValues(alpha: 0.25)
                      : (isUrgente
                          ? const Color(0xFFD97706).withValues(alpha: 0.25)
                          : const Color(0xFF1967D2).withValues(alpha: 0.25)),
                  child: Icon(
                    isEncuesta
                        ? Icons.poll_rounded
                        : (isUrgente ? Icons.priority_high_rounded : Icons.person),
                    color: isEncuesta
                        ? const Color(0xFF4DB6AC)
                        : (isUrgente ? const Color(0xFFFBBF24) : const Color(0xFF8AB4F8)),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              ann['autor_nombre'] ?? 'Profesor',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (isEncuesta)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF00897B).withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                '📊 Encuesta',
                                style: TextStyle(color: Color(0xFF4DB6AC), fontSize: 10.5, fontWeight: FontWeight.bold),
                              ),
                            )
                          else if (isUrgente)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD97706).withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                '📌 Importante',
                                style: TextStyle(color: Color(0xFFFBBF24), fontSize: 10.5, fontWeight: FontWeight.bold),
                              ),
                            ),
                        ],
                      ),
                      Text(
                        _formatPostDate(ann['created_at']),
                        style: TextStyle(fontSize: 11.5, color: Colors.white.withValues(alpha: 0.6)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Message / Question
            Text(
              ann['mensaje'] ?? '',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.95),
                fontSize: isEncuesta ? 15.5 : 14.5,
                fontWeight: isEncuesta ? FontWeight.w600 : FontWeight.normal,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),

            // INTERACTIVE POLL OPTIONS
            if (isEncuesta && options.isNotEmpty) ...[
              const SizedBox(height: 4),
              ...options.asMap().entries.map((entry) {
                final int optIndex = entry.key;
                final opt = entry.value;
                final optId = opt['id'] ?? optIndex;
                final String optText = opt['text']?.toString() ?? 'Opción';
                final List<dynamic> optVotes = opt['votes'] is List ? (opt['votes'] as List) : [];
                final bool hasUserVoted = myUserId != null && optVotes.contains(myUserId);
                final double percent = totalVotes > 0 ? (optVotes.length / totalVotes) : 0.0;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: InkWell(
                    onTap: () => _votePoll(annId, optId is int ? optId : optIndex),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFF26292E),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: hasUserVoted ? const Color(0xFF00897B) : Colors.white12,
                          width: hasUserVoted ? 1.5 : 1.0,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          children: [
                            // Progress fill bar
                            FractionallySizedBox(
                              widthFactor: percent.clamp(0.0, 1.0),
                              child: Container(
                                color: (hasUserVoted
                                        ? const Color(0xFF00897B)
                                        : const Color(0xFF1967D2))
                                    .withValues(alpha: 0.28),
                              ),
                            ),
                            // Content text & vote count
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14.0),
                              child: Row(
                                children: [
                                  Icon(
                                    hasUserVoted ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                                    color: hasUserVoted ? const Color(0xFF4DB6AC) : Colors.white54,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      optText,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: hasUserVoted ? FontWeight.bold : FontWeight.w500,
                                        fontSize: 13.5,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    '${optVotes.length} (${(percent * 100).toInt()}%)',
                                    style: TextStyle(
                                      color: hasUserVoted ? const Color(0xFF4DB6AC) : Colors.white60,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
              Padding(
                padding: const EdgeInsets.only(top: 4.0, bottom: 8.0),
                child: Row(
                  children: [
                    Icon(Icons.how_to_vote_outlined, size: 14, color: Colors.white.withValues(alpha: 0.5)),
                    const SizedBox(width: 6),
                    Text(
                      '$totalVotes ${totalVotes == 1 ? 'voto' : 'votos'} en total • Toca para votar',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],

            // Attached file card (if present)
            if (archivoId != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF26292E),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      final apiUrl = auth.currentSchool?.apiUrl ?? '';
                      final token = auth.schoolToken ?? '';
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => FilePreviewScreen(
                            fileName: archivoNombre ?? 'Archivo adjunto',
                            fileUrl: '$apiUrl/archivos/view/$archivoId',
                            token: token,
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.blueAccent.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.insert_drive_file_rounded, color: Colors.blueAccent, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  archivoNombre ?? 'Archivo adjunto',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                const Text('Toca para ver o descargar', style: TextStyle(color: Colors.blueAccent, fontSize: 11)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, color: Colors.white54, size: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],

            const Divider(color: Colors.white12, height: 1),
            const SizedBox(height: 8),

            // Class comments section
            if (commentsLoading)
              const LinearProgressIndicator(color: Color(0xFF1967D2))
            else if (comments.isNotEmpty) ...[
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: comments.length,
                itemBuilder: (context, cIdx) {
                  final comm = comments[cIdx];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const CircleAvatar(
                          radius: 10,
                          backgroundColor: Colors.white24,
                          child: Icon(Icons.person, size: 12, color: Colors.white),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: const TextStyle(fontSize: 12.5),
                              children: [
                                TextSpan(
                                  text: '${comm['autor_nombre'] ?? 'Anónimo'}: ',
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                                TextSpan(
                                  text: comm['mensaje'] ?? '',
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],

            // Add comment input
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: textCommentController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Agregar un comentario de clase...',
                      hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12.5),
                      isDense: true,
                      filled: true,
                      fillColor: const Color(0xFF2A2D32),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.send_rounded, size: 18, color: Color(0xFF1967D2)),
                  onPressed: () {
                    if (textCommentController.text.trim().isEmpty) return;
                    _postCommentForAnnouncement(annId, textCommentController.text.trim());
                    textCommentController.clear();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- TRABAJO EN CLASE TAB (Categorías y Filtros: Todos / Tareas / Materiales) ---
  Widget _buildTrabajoEnClaseTab(String token) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';

    // Filter tasks based on _selectedWorkFilter
    final tareasOnly = _tasks.where((t) => (t['tipo'] ?? 'tarea') == 'tarea').toList();
    final materialesOnly = _tasks.where((t) => t['tipo'] == 'material').toList();

    List<dynamic> displayedList;
    if (_selectedWorkFilter == 'tarea') {
      displayedList = tareasOnly;
    } else if (_selectedWorkFilter == 'material') {
      displayedList = materialesOnly;
    } else {
      displayedList = _tasks;
    }

    return Scaffold(
      backgroundColor: const Color(0xFF131314),
      floatingActionButton: widget.isTeacher
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFF1967D2),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Crear Actividad', style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: () => _showCreateActivityModal(apiUrl, token),
            )
          : null,
      body: Column(
        children: [
          // Filter Chips Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
            color: const Color(0xFF131314),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text('Todos (${_tasks.length})'),
                    selected: _selectedWorkFilter == 'todos',
                    selectedColor: const Color(0xFF1967D2),
                    backgroundColor: const Color(0xFF26292E),
                    labelStyle: TextStyle(
                      color: _selectedWorkFilter == 'todos' ? Colors.white : Colors.white70,
                      fontWeight: _selectedWorkFilter == 'todos' ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) => setState(() => _selectedWorkFilter = 'todos'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.assignment_rounded, size: 14, color: Colors.blueAccent),
                        const SizedBox(width: 6),
                        Text('Tareas (${tareasOnly.length})'),
                      ],
                    ),
                    selected: _selectedWorkFilter == 'tarea',
                    selectedColor: const Color(0xFF1967D2),
                    backgroundColor: const Color(0xFF26292E),
                    labelStyle: TextStyle(
                      color: _selectedWorkFilter == 'tarea' ? Colors.white : Colors.white70,
                      fontWeight: _selectedWorkFilter == 'tarea' ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) => setState(() => _selectedWorkFilter = 'tarea'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.menu_book_rounded, size: 14, color: Color(0xFFCE93D8)),
                        const SizedBox(width: 6),
                        Text('Materiales (${materialesOnly.length})'),
                      ],
                    ),
                    selected: _selectedWorkFilter == 'material',
                    selectedColor: const Color(0xFF8E24AA),
                    backgroundColor: const Color(0xFF26292E),
                    labelStyle: TextStyle(
                      color: _selectedWorkFilter == 'material' ? Colors.white : Colors.white70,
                      fontWeight: _selectedWorkFilter == 'material' ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) => setState(() => _selectedWorkFilter = 'material'),
                  ),
                ],
              ),
            ),
          ),

          // List of Activities / Materials
          Expanded(
            child: displayedList.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _selectedWorkFilter == 'material'
                              ? Icons.menu_book_outlined
                              : Icons.assignment_outlined,
                          size: 54,
                          color: Colors.white.withValues(alpha: 0.3),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _selectedWorkFilter == 'material'
                              ? 'No hay materiales de estudio compartidos'
                              : (_selectedWorkFilter == 'tarea'
                                  ? 'No hay tareas asignadas en esta materia'
                                  : 'No hay actividades publicadas aún'),
                          style: const TextStyle(color: Colors.white70, fontSize: 14.5),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                    itemCount: displayedList.length,
                    itemBuilder: (context, index) {
                      final t = displayedList[index];
                      final bool isMaterial = (t['tipo'] == 'material');
                      final dateStr = _formatPostDate(t['created_at']);
                      final limitStr = t['fecha_limite'] != null
                          ? 'Entrega: ${_formatPostDate(t['fecha_limite'])}'
                          : 'Sin fecha límite';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E2024),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isMaterial
                                ? const Color(0xFFAB47BC).withValues(alpha: 0.3)
                                : Colors.white12,
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: isMaterial ? const Color(0xFF8E24AA) : const Color(0xFF1967D2),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Icon(
                                isMaterial ? Icons.menu_book_rounded : Icons.assignment_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  t['titulo'] ?? (isMaterial ? 'Material' : 'Tarea'),
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isMaterial
                                      ? const Color(0xFF8E24AA).withValues(alpha: 0.2)
                                      : const Color(0xFF1967D2).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isMaterial ? 'Material' : 'Tarea',
                                  style: TextStyle(
                                    color: isMaterial ? const Color(0xFFCE93D8) : const Color(0xFF8AB4F8),
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4.0),
                            child: Text(
                              isMaterial ? 'Material de estudio • $dateStr' : '$limitStr • $dateStr',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                          onTap: () {
                            if (widget.isTeacher) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ProfesorTareaDetailScreen(
                                    task: t,
                                    subject: widget.subject,
                                  ),
                                ),
                              ).then((_) => _loadMateriaData());
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ActividadDetailScreen(
                                    task: t,
                                    subject: widget.subject,
                                    isTeacher: false,
                                  ),
                                ),
                              ).then((_) => _loadMateriaData());
                            }
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // --- PERSONAS TAB ---
  Widget _buildPersonasTab() {
    String teacherName = '';
    if (widget.subject['profesor'] != null) {
      if (widget.subject['profesor'] is Map) {
        final p = widget.subject['profesor'] as Map<String, dynamic>;
        teacherName = '${p['nombre'] ?? ''} ${p['apellido'] ?? ''}'.trim();
      } else {
        teacherName = widget.subject['profesor'].toString();
      }
    } else if (widget.subject['profesor_nombre'] != null) {
      teacherName = widget.subject['profesor_nombre'].toString();
    }
    if (teacherName.isEmpty) teacherName = 'Profesor Titular';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section: Profesores
          const Text(
            'Profesores',
            style: TextStyle(color: Color(0xFF8AB4F8), fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Divider(color: Color(0xFF8AB4F8), thickness: 1.5),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              radius: 20,
              backgroundColor: const Color(0xFF1967D2),
              child: Text(
                teacherName.isNotEmpty ? teacherName[0].toUpperCase() : 'P',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
            title: Text(teacherName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
            subtitle: Text('Docente a cargo', style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13)),
          ),
          const SizedBox(height: 28),

          // Section: Compañeros de clase
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Compañeros de clase',
                style: TextStyle(color: Color(0xFF8AB4F8), fontSize: 20, fontWeight: FontWeight.bold),
              ),
              if (_alumnos.isNotEmpty)
                Text('${_alumnos.length} alumnos', style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13)),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(color: Color(0xFF8AB4F8), thickness: 1.5),
          const SizedBox(height: 10),

          if (_alumnos.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Text(
                'No hay información de compañeros para este curso.',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13),
              ),
            )
          else
            ..._alumnos.map((st) {
              final stName = '${st['nombre'] ?? ''} ${st['apellido'] ?? ''}'.trim();
              final initial = stName.isNotEmpty ? stName[0].toUpperCase() : 'A';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6.0),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: const Color(0xFF2A2D32),
                      child: Text(initial, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        stName.isNotEmpty ? stName : 'Alumno',
                        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final token = auth.schoolToken ?? '';
    final name = widget.subject['nombre'] ?? 'Materia';

    return Scaffold(
      backgroundColor: const Color(0xFF131314),
      appBar: AppBar(
        backgroundColor: const Color(0xFF131314),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          name,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (widget.isTeacher)
            IconButton(
              icon: const Icon(Icons.grading_rounded, color: SchoolTheme.electricCyan),
              tooltip: 'Pruebas y Evaluaciones con Fecha',
              onPressed: () {
                final auth = Provider.of<AuthProvider>(context, listen: false);
                final sId = widget.subject['id'] is int ? widget.subject['id'] as int : int.tryParse(widget.subject['id']?.toString() ?? '1') ?? 1;
                final cursoName = (widget.subject['curso'] ?? widget.subject['curso_nombre'] ?? '').toString();
                ProfesorEvaluacionesModal.show(
                  context,
                  materiaId: sId,
                  materiaNombre: name,
                  curso: cursoName,
                  apiUrl: auth.currentSchool?.apiUrl ?? '',
                  token: auth.schoolToken ?? '',
                );
              },
            ),
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            tooltip: 'Información de la clase',
            onPressed: () {
              // Show class info modal
            },
          ),
          IconButton(
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: () {},
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1967D2)))
          : IndexedStack(
              index: _currentTabIndex,
              children: [
                _buildNovedadesTab(),
                _buildTrabajoEnClaseTab(token),
                _buildPersonasTab(),
              ],
            ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          indicatorColor: const Color(0xFF1967D2).withValues(alpha: 0.35),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const TextStyle(color: Color(0xFF8AB4F8), fontSize: 12, fontWeight: FontWeight.bold);
            }
            return const TextStyle(color: Colors.white60, fontSize: 12);
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: Color(0xFF8AB4F8), size: 24);
            }
            return const IconThemeData(color: Colors.white60, size: 24);
          }),
        ),
        child: NavigationBar(
          backgroundColor: const Color(0xFF1E2024),
          selectedIndex: _currentTabIndex,
          onDestinationSelected: (idx) {
            setState(() => _currentTabIndex = idx);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              selectedIcon: Icon(Icons.chat_bubble_rounded),
              label: 'Novedades',
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment_rounded),
              label: 'Trabajo en clase',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_outline_rounded),
              selectedIcon: Icon(Icons.people_rounded),
              label: 'Personas',
            ),
          ],
        ),
      ),
    );
  }
}
