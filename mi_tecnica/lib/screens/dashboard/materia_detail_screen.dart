import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import '../../providers/auth_provider.dart';
import '../../core/api/api_client.dart';
import '../drive/file_preview_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class MateriaDetailScreen extends StatefulWidget {
  final Map<String, dynamic> subject;
  final bool isTeacher;
  const MateriaDetailScreen({super.key, required this.subject, required this.isTeacher});

  @override
  State<MateriaDetailScreen> createState() => _MateriaDetailScreenState();
}

class _MateriaDetailScreenState extends State<MateriaDetailScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false;
  List<dynamic> _tasks = [];
  List<dynamic> _announcements = [];
  Map<int, List<dynamic>> _announcementComments = {}; // maps comunicado_id to comments
  Map<int, bool> _announcementCommentsLoading = {};
  String? _errorMessage;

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
    _tabController = TabController(length: 3, vsync: this);
    _loadMateriaData();
  }

  @override
  void dispose() {
    _tabController.dispose();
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

      setState(() {
        _tasks = taskData;
        _announcements = announcementData;
        _isLoading = false;
      });

      // Load comments for announcements
      for (var ann in announcementData) {
        final id = ann['id'] as int;
        _loadCommentsForAnnouncement(id);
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al comentar: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _pickAndUploadTaskAttachment(StateSetter setStateDialog, String apiUrl, String token) async {
    try {
      final result = await FilePicker.platform.pickFiles();
      if (result == null || result.files.single.path == null) return;

      setStateDialog(() => _isFileUploading = true);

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
        setStateDialog(() {
          _attachedFileId = data['id'];
          _attachedFileName = name;
          _isFileUploading = false;
        });
      } else {
        throw Exception('Error en servidor: ${response.statusCode}');
      }
    } catch (e) {
      setStateDialog(() => _isFileUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al subir archivo: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _showCreateTaskDialog(String apiUrl, String token) {
    _attachedFileId = null;
    _attachedFileName = null;
    _selectedDueDate = null;
    _selectedTime = null;
    _isFileUploading = false;

    showDialog(
      context: context,
      builder: (context) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final primaryColor = auth.getPrimaryColor();
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text('Crear Tarea (Classroom)'),
              content: Form(
                key: _newTaskFormKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _taskTitleController,
                        decoration: const InputDecoration(labelText: 'Título de la tarea', border: OutlineInputBorder()),
                        validator: (v) => v == null || v.isEmpty ? 'Campo requerido' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _taskDescController,
                        decoration: const InputDecoration(
                          labelText: 'Instrucciones / Descripción',
                          helperText: 'Puedes usar guiones "-" para hacer items.',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 4,
                        validator: (v) => v == null || v.isEmpty ? 'Campo requerido' : null,
                      ),
                      const SizedBox(height: 16),
                      // Due date selection
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.calendar_month),
                              label: Text(_selectedDueDate == null 
                                  ? 'Fecha de Entrega' 
                                  : '${_selectedDueDate!.day}/${_selectedDueDate!.month}/${_selectedDueDate!.year}'),
                              onPressed: () async {
                                final now = DateTime.now();
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: now.add(const Duration(days: 1)),
                                  firstDate: now,
                                  lastDate: now.add(const Duration(days: 365)),
                                );
                                if (picked != null) {
                                  setStateDialog(() => _selectedDueDate = picked);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.access_time),
                              label: Text(_selectedTime == null 
                                  ? 'Hora de Entrega' 
                                  : _selectedTime!.format(context)),
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: const TimeOfDay(hour: 23, minute: 59),
                                );
                                if (picked != null) {
                                  setStateDialog(() => _selectedTime = picked);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // File attachment
                      if (_isFileUploading)
                        const Center(child: CircularProgressIndicator())
                      else if (_attachedFileId != null)
                        Row(
                          children: [
                            const Icon(Icons.attach_file, color: Colors.green),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(_attachedFileName ?? 'Archivo adjunto', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: Colors.red),
                              onPressed: () => setStateDialog(() {
                                _attachedFileId = null;
                                _attachedFileName = null;
                              }),
                            ),
                          ],
                        )
                      else
                        OutlinedButton.icon(
                          icon: const Icon(Icons.upload_file),
                          label: const Text('Adjuntar Archivo de Instrucciones'),
                          onPressed: () => _pickAndUploadTaskAttachment(setStateDialog, apiUrl, token),
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                  onPressed: _isFileUploading ? null : () async {
                    if (!_newTaskFormKey.currentState!.validate()) return;
                    try {
                      String? isoLimit;
                      if (_selectedDueDate != null) {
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
                          if (isoLimit != null) 'fecha_limite': isoLimit,
                          if (_attachedFileId != null) 'archivo_id': _attachedFileId,
                        },
                        token,
                      );
                      Navigator.pop(context);
                      _taskTitleController.clear();
                      _taskDescController.clear();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Tarea publicada con éxito')),
                      );
                      _loadMateriaData();
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                      );
                    }
                  },
                  child: const Text('Publicar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _publishAnnouncement() async {
    if (_announcementController.text.trim().isEmpty) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final materiaId = widget.subject['id'] ?? 1;

    try {
      await ApiClient.postSchoolData(
        apiUrl,
        '/campus/comunicados',
        {
          'mensaje': _announcementController.text.trim(),
          'materia_id': materiaId,
        },
        token,
      );
      _announcementController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aviso publicado con éxito')),
      );
      _loadMateriaData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al publicar: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final primaryColor = auth.getPrimaryColor();
    final secondaryColor = auth.getSecondaryColor();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final name = widget.subject['nombre'] ?? 'Materia';

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF3F4F6),
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: secondaryColor,
          tabs: const [
            Tab(text: 'Novedades', icon: Icon(Icons.forum_rounded)),
            Tab(text: 'Tareas', icon: Icon(Icons.assignment_rounded)),
            Tab(text: 'Alumnos', icon: Icon(Icons.group_rounded)),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildNovedadesTab(primaryColor),
                _buildTareasTab(primaryColor, secondaryColor, auth.schoolToken ?? ''),
                _buildAlumnosTab(primaryColor),
              ],
            ),
    );
  }

  Widget _buildNovedadesTab(Color primaryColor) {
    final isTeacher = widget.isTeacher;

    return Column(
      children: [
        if (isTeacher)
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _announcementController,
                        decoration: const InputDecoration(
                          hintText: 'Anuncia algo a tu clase...',
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.send_rounded, color: primaryColor),
                      onPressed: _publishAnnouncement,
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: _announcements.isEmpty
              ? const Center(child: Text('No hay anuncios o novedades en esta materia.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _announcements.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final ann = _announcements[index];
                    final annId = ann['id'] as int;
                    final comments = _announcementComments[annId] ?? [];
                    final commentsLoading = _announcementCommentsLoading[annId] ?? false;
                    final textCommentController = TextEditingController();

                    return Card(
                      color: Theme.of(context).cardColor,
                      elevation: 2,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: primaryColor.withOpacity(0.1),
                                  child: Icon(Icons.person, color: primaryColor),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(ann['autor_nombre'] ?? 'Profesor', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    Text(ann['created_at']?.toString().split('T').first ?? '', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(ann['mensaje'] ?? '', style: const TextStyle(fontSize: 15)),
                            const Divider(height: 24),
                            // Comments Section
                            const Text('Comentarios de la clase', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                            const SizedBox(height: 8),
                            if (commentsLoading)
                              const LinearProgressIndicator()
                            else if (comments.isEmpty)
                              const Text('No hay comentarios aún.', style: TextStyle(fontSize: 12, color: Colors.grey))
                            else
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
                                        CircleAvatar(
                                          radius: 12,
                                          backgroundColor: Colors.grey.shade300,
                                          child: const Icon(Icons.person, size: 14, color: Colors.white),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: RichText(
                                            text: TextSpan(
                                              style: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color, fontSize: 13),
                                              children: [
                                                TextSpan(text: '${comm['autor_nombre'] ?? 'Anónimo'}: ', style: const TextStyle(fontWeight: FontWeight.bold)),
                                                TextSpan(text: comm['mensaje'] ?? ''),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: textCommentController,
                                    decoration: const InputDecoration(
                                      hintText: 'Responder...',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    ),
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: Icon(Icons.send, size: 20, color: primaryColor),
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
                  },
                ),
        ),
      ],
    );
  }

  void _showDeliverTaskDialog(dynamic task) {
    final commentController = TextEditingController();
    int? uploadedArchivoId;
    String? uploadedFileName;
    bool isUploading = false;
    List<dynamic> deliveryComments = [];
    bool commentsLoading = true;
    final discussionCommentController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final primaryColor = auth.getPrimaryColor();
        final apiUrl = auth.currentSchool?.apiUrl ?? '';
        final token = auth.schoolToken ?? '';

        return StatefulBuilder(
          builder: (context, setStateDialog) {
            // Load delivery comments & grade info
            if (commentsLoading) {
              // We check if student has a delivery first
              ApiClient.getSchoolData(apiUrl, '/campus/mis-entregas', token).then((deliveries) {
                final myDel = deliveries.firstWhere((d) => d['tarea_id'] == task['id'], orElse: () => null);
                if (myDel != null) {
                  final delId = myDel['id'];
                  ApiClient.getSchoolData(apiUrl, '/campus/entregas/$delId/comentarios', token).then((comms) {
                    setStateDialog(() {
                      deliveryComments = comms;
                      commentsLoading = false;
                    });
                  }).catchError((_) {
                    setStateDialog(() => commentsLoading = false);
                  });
                } else {
                  setStateDialog(() => commentsLoading = false);
                }
              }).catchError((_) {
                setStateDialog(() => commentsLoading = false);
              });
            }

            final instructions = task['descripcion'] ?? '';
            final limitStr = task['fecha_limite'] != null 
                ? 'Fecha límite: ${task['fecha_limite'].toString().split('T').first}' 
                : 'Sin fecha límite';

            return AlertDialog(
              title: Text('Entregar Tarea: ${task['titulo']}'),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(limitStr, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange)),
                      const SizedBox(height: 8),
                      // Styled Instructions with items/bullet support
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: instructions.toString().split('\n').map<Widget>((line) {
                            if (line.trim().startsWith('-')) {
                              return Padding(
                                padding: const EdgeInsets.only(left: 8.0, top: 2.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                                    Expanded(child: Text(line.trim().substring(1).trim())),
                                  ],
                                ),
                              );
                            }
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2.0),
                              child: Text(line),
                            );
                          }).toList(),
                        ),
                      ),
                      if (task['archivo_id'] != null) ...[
                        const SizedBox(height: 12),
                        const Text('Material de la Tarea:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.file_present, color: Colors.blue),
                          title: const Text('Descargar archivo adjunto de la tarea'),
                          trailing: const Icon(Icons.download),
                          onTap: () async {
                            final downloadUrl = '$apiUrl/archivos/descargar/${task['archivo_id']}';
                            final uri = Uri.parse(downloadUrl);
                            if (await canLaunchUrl(uri)) {
                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('No se pudo abrir el enlace de descarga')),
                              );
                            }
                          },
                        ),
                      ],
                      const SizedBox(height: 16),
                      TextField(
                        controller: commentController,
                        decoration: const InputDecoration(
                          labelText: 'Comentario de la entrega (Opcional)',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),
                      if (isUploading)
                        const Row(
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(width: 12),
                            Text('Subiendo archivo...', style: TextStyle(fontSize: 12)),
                          ],
                        )
                      else if (uploadedArchivoId != null)
                        Row(
                          children: [
                            const Icon(Icons.attach_file, color: Colors.green),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                uploadedFileName ?? 'Archivo adjunto',
                                style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 13),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: Colors.red),
                              onPressed: () {
                                setStateDialog(() {
                                  uploadedArchivoId = null;
                                  uploadedFileName = null;
                                });
                              },
                            )
                          ],
                        )
                      else
                        OutlinedButton.icon(
                          icon: const Icon(Icons.upload_file),
                          label: const Text('Adjuntar Mi Entrega'),
                          onPressed: () async {
                            try {
                              final result = await FilePicker.platform.pickFiles();
                              if (result == null || result.files.single.path == null) return;
                              
                              setStateDialog(() => isUploading = true);
                              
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
                                setStateDialog(() {
                                  uploadedArchivoId = data['id'];
                                  uploadedFileName = name;
                                  isUploading = false;
                                });
                              } else {
                                throw Exception('Error en servidor: ${response.statusCode}');
                              }
                            } catch (e) {
                              setStateDialog(() => isUploading = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error al subir: $e'), backgroundColor: Colors.redAccent),
                              );
                            }
                          },
                        ),
                      // Discussion comments below (Only if student already submitted or if delivery exists)
                      const Divider(height: 32),
                      const Text('Discusión / Comentarios de entrega', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                      const SizedBox(height: 8),
                      if (commentsLoading)
                        const Center(child: CircularProgressIndicator())
                      else if (deliveryComments.isEmpty)
                        const Text('No hay comentarios de chat aún.', style: TextStyle(fontSize: 12, color: Colors.grey))
                      else
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: deliveryComments.length,
                          itemBuilder: (context, cIdx) {
                            final comm = deliveryComments[cIdx];
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const CircleAvatar(radius: 12, child: Icon(Icons.person, size: 12)),
                              title: Text(comm['autor_nombre'] ?? 'Anónimo', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              subtitle: Text(comm['mensaje'] ?? '', style: const TextStyle(fontSize: 12)),
                            );
                          },
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: discussionCommentController,
                              decoration: const InputDecoration(hintText: 'Preguntar al profesor...', isDense: true, border: OutlineInputBorder()),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.send, size: 18),
                            onPressed: () async {
                              if (discussionCommentController.text.trim().isEmpty) return;
                              // We must find delivery_id to comment
                              try {
                                final deliveries = await ApiClient.getSchoolData(apiUrl, '/campus/mis-entregas', token);
                                final myDel = deliveries.firstWhere((d) => d['tarea_id'] == task['id'], orElse: () => null);
                                if (myDel != null) {
                                  final delId = myDel['id'];
                                  await ApiClient.postSchoolData(
                                    apiUrl,
                                    '/campus/entregas/$delId/comentarios',
                                    {'mensaje': discussionCommentController.text.trim()},
                                    token,
                                  );
                                  discussionCommentController.clear();
                                  setStateDialog(() => commentsLoading = true); // Reload
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Primero debes entregar la tarea para abrir el chat de discusión')),
                                  );
                                }
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                  onPressed: isUploading ? null : () async {
                    try {
                      await ApiClient.postSchoolData(
                        apiUrl,
                        '/campus/entregas',
                        {
                          'tarea_id': task['id'],
                          'comentario': commentController.text.trim(),
                          if (uploadedArchivoId != null) 'archivo_id': uploadedArchivoId,
                        },
                        token,
                      );
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Trabajo entregado con éxito')),
                      );
                      _loadMateriaData();
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                      );
                    }
                  },
                  child: const Text('Entregar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showTaskDeliveriesDialog(dynamic task) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final primaryColor = auth.getPrimaryColor();
    
    List<dynamic> list = [];
    bool loading = true;
    String? err;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            if (loading) {
              ApiClient.getSchoolData(apiUrl, '/campus/entregas/tarea/${task['id']}', token).then((data) {
                setStateDialog(() {
                  list = data;
                  loading = false;
                });
              }).catchError((e) {
                setStateDialog(() {
                  err = e.toString();
                  loading = false;
                });
              });
            }

            return AlertDialog(
              title: Text('Entregas - ${task['titulo']}'),
              content: SizedBox(
                width: double.maxFinite,
                height: 400,
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : err != null
                        ? Center(child: Text('Error: $err', style: const TextStyle(color: Colors.red)))
                        : list.isEmpty
                            ? const Center(child: Text('No hay alumnos inscritos en este curso.'))
                            : ListView.separated(
                                itemCount: list.length,
                                separatorBuilder: (_, __) => const Divider(),
                                itemBuilder: (context, index) {
                                  final item = list[index];
                                  final entregado = item['entregado'] == true;
                                  final comment = item['comentario'] ?? '';
                                  final fileId = item['archivo_id'];
                                  final entregaId = item['entrega_id'];

                                  return ListTile(
                                    title: Text(item['nombre'] ?? 'Alumno', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('DNI: ${item['dni'] ?? ''}'),
                                        if (entregado) ...[
                                          Text('Fecha: ${item['fecha_entrega'] ?? ''}', style: const TextStyle(fontSize: 12)),
                                          if (comment.toString().isNotEmpty)
                                            Text('Comentario: "$comment"', style: const TextStyle(fontStyle: FontStyle.italic)),
                                        ],
                                      ],
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (entregado && fileId != null)
                                          IconButton(
                                            icon: Icon(Icons.preview_rounded, color: primaryColor),
                                            tooltip: 'Visualizar Archivo',
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) => FilePreviewScreen(
                                                    fileName: 'entrega_${item['nombre']}.bin',
                                                    fileUrl: '$apiUrl/archivos/view/$fileId',
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        if (entregado && entregaId != null)
                                          IconButton(
                                            icon: const Icon(Icons.grade, color: Colors.amber),
                                            tooltip: 'Calificar (sobre 100)',
                                            onPressed: () => _showGradeDeliveryDialog(entregaId, item['nombre'] ?? 'Alumno'),
                                          ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: (entregado ? Colors.green : Colors.red).withOpacity(0.15),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            entregado ? 'Entregó' : 'Pendiente',
                                            style: TextStyle(
                                              color: entregado ? Colors.green : Colors.red,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cerrar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showGradeDeliveryDialog(int entregaId, String studentName) {
    final gradeController = TextEditingController();
    final feedbackController = TextEditingController();
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final primaryColor = auth.getPrimaryColor();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Calificar a $studentName (Clasificación /100)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: gradeController,
                decoration: const InputDecoration(labelText: 'Calificación (1 - 100)', border: OutlineInputBorder()),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: feedbackController,
                decoration: const InputDecoration(labelText: 'Feedback / Devolución', border: OutlineInputBorder()),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
              onPressed: () async {
                final gradeVal = double.tryParse(gradeController.text);
                if (gradeVal == null || gradeVal < 1 || gradeVal > 100) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Por favor, ingresa una calificación válida entre 1 y 100.')),
                  );
                  return;
                }
                try {
                  await ApiClient.postSchoolData(
                    apiUrl,
                    '/campus/entregas/$entregaId/calificar',
                    {
                      'nota': gradeVal,
                      'feedback': feedbackController.text.trim(),
                    },
                    token,
                  );
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Calificación registrada con éxito')),
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                }
              },
              child: const Text('Calificar'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTareasTab(Color primaryColor, Color secondaryColor, String token) {
    final auth = Provider.of<AuthProvider>(context);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final isTeacher = widget.isTeacher;
    debugPrint('=== DEBUG PAPEL TAREA DETALLES ===');
    debugPrint('User email: ${auth.currentUser?.email}');
    debugPrint('User name: ${auth.currentUser?.name}');
    debugPrint('User roleName: ${auth.currentUser?.roleName}');
    debugPrint('isTeacher: $isTeacher');

    return Column(
      children: [
        if (isTeacher)
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Crear Tarea para el Curso'),
              onPressed: () => _showCreateTaskDialog(apiUrl, token),
            ),
          ),
        Expanded(
          child: _tasks.isEmpty
              ? const Center(child: Text('No hay tareas creadas para esta materia.'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _tasks.length,
                  itemBuilder: (context, index) {
                    final t = _tasks[index];
                    return Card(
                      color: Theme.of(context).cardColor,
                      elevation: 2,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: secondaryColor.withOpacity(0.1),
                          child: Icon(Icons.assignment_rounded, color: secondaryColor),
                        ),
                        title: Text(t['titulo'] ?? 'Tarea', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(t['descripcion'] ?? ''),
                        trailing: Icon(isTeacher ? Icons.people_outline : Icons.send_rounded, color: primaryColor),
                        onTap: isTeacher ? () => _showTaskDeliveriesDialog(t) : () => _showDeliverTaskDialog(t),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAlumnosTab(Color primaryColor) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Theme.of(context).cardColor,
          elevation: 1,
          child: const Column(
            children: [
              ListTile(
                leading: CircleAvatar(child: Text('AG')),
                title: Text('Alejo García'),
                subtitle: Text('Legajo: 56782'),
              ),
              Divider(height: 1),
              ListTile(
                leading: CircleAvatar(child: Text('CG')),
                title: Text('Carlos Gómez'),
                subtitle: Text('Legajo: 55431'),
              ),
              Divider(height: 1),
              ListTile(
                leading: CircleAvatar(child: Text('AL')),
                title: Text('Ana López'),
                subtitle: Text('Legajo: 55902'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
