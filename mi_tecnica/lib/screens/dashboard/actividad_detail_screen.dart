import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../../providers/auth_provider.dart';
import '../../core/api/api_client.dart';
import '../drive/file_preview_screen.dart';
import '../../core/theme/school_theme.dart';

class ActividadDetailScreen extends StatefulWidget {
  final dynamic task;
  final Map<String, dynamic> subject;
  final bool isTeacher;

  const ActividadDetailScreen({
    super.key,
    required this.task,
    required this.subject,
    required this.isTeacher,
  });

  @override
  State<ActividadDetailScreen> createState() => _ActividadDetailScreenState();
}

class _ActividadDetailScreenState extends State<ActividadDetailScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _myDelivery;
  List<dynamic> _privateComments = [];
  bool _loadingPrivateComments = false;
  final TextEditingController _privateCommentCtrl = TextEditingController();

  // Submission upload state
  bool _isUploadingWork = false;
  int? _uploadedFileId;
  String? _uploadedFileName;

  // Draggable bottom sheet controller
  final DraggableScrollableController _sheetController = DraggableScrollableController();
  double _currentSheetSize = 0.16;
  double _minSheetSize = 0.16;

  @override
  void initState() {
    super.initState();
    _loadDeliveryData();
    _sheetController.addListener(() {
      if (_sheetController.isAttached) {
        setState(() {
          _currentSheetSize = _sheetController.size;
        });
      }
    });
  }

  @override
  void dispose() {
    _privateCommentCtrl.dispose();
    _sheetController.dispose();
    super.dispose();
  }

  void _toggleSheet() {
    if (!_sheetController.isAttached) return;
    if (_sheetController.size < 0.4) {
      _sheetController.animateTo(
        0.92,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _sheetController.animateTo(
        _minSheetSize,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _loadDeliveryData() async {
    setState(() => _isLoading = true);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    if (widget.isTeacher || widget.task['tipo'] == 'material') {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final deliveries = await ApiClient.getSchoolData(apiUrl, '/campus/mis-entregas', token);
      final taskId = widget.task['id'];
      final delivery = deliveries.firstWhere(
        (d) => d['tarea_id'] == taskId,
        orElse: () => null,
      );

      setState(() {
        _myDelivery = delivery;
        if (delivery != null && delivery['archivo_id'] != null) {
          _uploadedFileId = delivery['archivo_id'];
          _uploadedFileName = delivery['archivo_nombre'] ?? 'Archivo adjunto';
        }
        _isLoading = false;
      });

      if (delivery != null && delivery['id'] != null) {
        _loadPrivateComments(delivery['id']);
      }
    } catch (e) {
      debugPrint('Error cargando entrega de alumno: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadPrivateComments(int deliveryId) async {
    setState(() => _loadingPrivateComments = true);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    try {
      final comms = await ApiClient.getSchoolData(apiUrl, '/campus/entregas/$deliveryId/comentarios', token);
      setState(() {
        _privateComments = comms;
        _loadingPrivateComments = false;
      });
    } catch (e) {
      setState(() => _loadingPrivateComments = false);
    }
  }

  Future<void> _sendPrivateComment() async {
    final text = _privateCommentCtrl.text.trim();
    if (text.isEmpty) return;

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    try {
      int? deliveryId = _myDelivery?['id'];

      // If no delivery exists yet, create one so the conversation is linked
      if (deliveryId == null) {
        final newDel = await ApiClient.postSchoolData(
          apiUrl,
          '/campus/entregas',
          {
            'tarea_id': widget.task['id'],
            'comentario': '',
          },
          token,
        );
        deliveryId = newDel['id'];
        _myDelivery = newDel;
      }

      await ApiClient.postSchoolData(
        apiUrl,
        '/campus/entregas/$deliveryId/comentarios',
        {'mensaje': text},
        token,
      );
      _privateCommentCtrl.clear();
      _loadPrivateComments(deliveryId!);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al enviar comentario: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _pickAndUploadWorkFile() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    try {
      final result = await FilePicker.platform.pickFiles();
      if (result == null || result.files.single.path == null) return;

      setState(() => _isUploadingWork = true);
      final path = result.files.single.path!;
      final name = result.files.single.name;

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$apiUrl/archivos/upload'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath('file', path));

      final response = await request.send();
      if (response.statusCode == 200 || response.statusCode == 201) {
        final resStr = await response.stream.bytesToString();
        final Map<String, dynamic> data = json.decode(resStr);
        setState(() {
          _uploadedFileId = data['id'];
          _uploadedFileName = name;
          _isUploadingWork = false;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✓ Archivo adjuntado')),
          );
        }
      } else {
        throw Exception('Error del servidor: ${response.statusCode}');
      }
    } catch (e) {
      setState(() => _isUploadingWork = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al subir: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _submitOrToggleDelivery() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final taskId = widget.task['id'];

    if (_myDelivery != null) {
      // Un-submit / Anular entrega
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E2024),
          title: const Text('¿Anular la entrega?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: const Text(
            'Se anulará la entrega para que puedas modificar los archivos adjuntos o comentarios.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Anular entrega'),
            ),
          ],
        ),
      );

      if (confirm == true) {
        setState(() {
          _myDelivery = null;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Entrega anulada. Puedes modificarla ahora.')),
          );
        }
      }
      return;
    }

    // Submit work
    try {
      final res = await ApiClient.postSchoolData(
        apiUrl,
        '/campus/entregas',
        {
          'tarea_id': taskId,
          'comentario': _privateCommentCtrl.text.trim(),
          if (_uploadedFileId != null) 'archivo_id': _uploadedFileId,
        },
        token,
      );
      setState(() {
        _myDelivery = res;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✓ Trabajo entregado con éxito')),
        );
      }
      _loadDeliveryData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al entregar: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  String _formatDueDate(dynamic dateVal) {
    if (dateVal == null) return 'Sin fecha límite';
    try {
      final dt = DateTime.parse(dateVal.toString());
      final months = [
        'ene', 'feb', 'mar', 'abr', 'may', 'jun',
        'jul', 'ago', 'sept', 'oct', 'nov', 'dic'
      ];
      final month = months[dt.month - 1];
      final hour = dt.hour.toString().padLeft(2, '0');
      final minute = dt.minute.toString().padLeft(2, '0');
      return '${dt.day} $month, $hour:$minute';
    } catch (_) {
      return dateVal.toString().split('T').first;
    }
  }

  void _openFilePreviewOrDownload(int archivoId, String filename) {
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

  void _showClassCommentsSheet() {
    final commentCtrl = TextEditingController();
    List<dynamic> comments = [];
    bool loading = true;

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
            final auth = Provider.of<AuthProvider>(context, listen: false);
            final apiUrl = auth.currentSchool?.apiUrl ?? '';
            final token = auth.schoolToken ?? '';
            final materiaId = widget.subject['id'] ?? 1;

            if (loading) {
              ApiClient.getSchoolData(apiUrl, '/campus/comunicados?materia_id=$materiaId', token).then((comms) {
                setModalState(() {
                  comments = comms;
                  loading = false;
                });
              }).catchError((_) {
                setModalState(() => loading = false);
              });
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + SchoolTheme.safeBottomPadding(ctx, extra: 20),
                left: 20,
                right: 20,
                top: 16,
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade600,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Comentarios de clase',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: loading
                          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1967D2)))
                          : comments.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No hay comentarios de la clase aún.\n¡Sé el primero en comentar!',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.white54, fontSize: 13),
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: comments.length,
                                  separatorBuilder: (_, __) => const Divider(color: Colors.white12, height: 16),
                                  itemBuilder: (c, idx) {
                                    final comm = comments[idx];
                                    return Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        CircleAvatar(
                                          radius: 14,
                                          backgroundColor: Colors.blueAccent.withValues(alpha: 0.2),
                                          child: const Icon(Icons.person, size: 16, color: Colors.blueAccent),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                comm['autor_nombre'] ?? 'Alumno',
                                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                comm['mensaje'] ?? '',
                                                style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: commentCtrl,
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'Agregar un comentario de clase...',
                              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13),
                              filled: true,
                              fillColor: const Color(0xFF2A2D32),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.send_rounded, color: Color(0xFF1967D2)),
                          onPressed: () async {
                            final text = commentCtrl.text.trim();
                            if (text.isEmpty) return;
                            try {
                              await ApiClient.postSchoolData(
                                apiUrl,
                                '/campus/comunicados',
                                {'materia_id': materiaId, 'mensaje': text},
                                token,
                              );
                              commentCtrl.clear();
                              setModalState(() => loading = true);
                            } catch (_) {}
                          },
                        ),
                      ],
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

  Widget _buildAttachmentCard(int archivoId, String filename) {
    final lower = filename.toLowerCase();
    bool isWord = lower.endsWith('.doc') || lower.endsWith('.docx') || lower.contains('doc');
    bool isPdf = lower.endsWith('.pdf');

    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2024),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openFilePreviewOrDownload(archivoId, filename),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isWord ? const Color(0xFF185ABD) : (isPdf ? const Color(0xFFDC2626) : const Color(0xFF2563EB)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: isWord
                        ? const Text('W', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18))
                        : (isPdf
                            ? const Text('PDF', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11))
                            : const Icon(Icons.insert_drive_file_rounded, color: Colors.white, size: 20)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    filename,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.more_vert_rounded, color: Colors.white70, size: 20),
                  onPressed: () => _openFilePreviewOrDownload(archivoId, filename),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _resolveTeacherName() {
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
    if (teacherName.isEmpty) teacherName = 'Profesor';
    return teacherName;
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.task['titulo'] ?? 'Proyecto';
    final desc = widget.task['descripcion'] ?? '';
    final dueDateStr = _formatDueDate(widget.task['fecha_limite']);
    final archivoId = widget.task['archivo_id'];
    final filename = widget.task['archivo_nombre'] ?? 'Documento adjunto';

    final bool isMaterial = (widget.task['tipo'] == 'material');
    final bool isDelivered = _myDelivery != null;
    final bool isGraded = isDelivered && _myDelivery!['calificacion'] != null;
    final nota = isGraded ? _myDelivery!['calificacion']['nota'] : null;
    final teacherName = _resolveTeacherName();
    final bottomInset = SchoolTheme.bottomInset(context);
    final screenH = MediaQuery.of(context).size.height;
    final collapsedSize = screenH > 0
        ? ((88.0 + bottomInset) / screenH).clamp(0.12, 0.30)
        : 0.16;
    _minSheetSize = collapsedSize;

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
      body: Stack(
        children: [
          // 1. Task Content Body (Scrollable background)
          Positioned.fill(
            bottom: isMaterial ? bottomInset : (88.0 + bottomInset),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20.0, 8.0, 20.0, 32.0 + bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 6),

                  if (isMaterial)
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
                    Text(
                      '100 puntos',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 14,
                      ),
                    ),
                  const SizedBox(height: 18),

                  InkWell(
                    onTap: _showClassCommentsSheet,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      child: Row(
                        children: [
                          const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF8AB4F8), size: 18),
                          const SizedBox(width: 10),
                          const Text(
                            'Agregar un comentario de clase',
                            style: TextStyle(
                              color: Color(0xFF8AB4F8),
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  const Divider(color: Colors.white12, thickness: 1),
                  const SizedBox(height: 14),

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
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14.5, height: 1.4),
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
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14.5, height: 1.4),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                  ],

                  if (archivoId != null) ...[
                    const Text(
                      'Archivos adjuntos',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildAttachmentCard(archivoId, filename),
                    const SizedBox(height: 4),

                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.white24),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        ),
                        onPressed: () => _openFilePreviewOrDownload(archivoId, filename),
                        child: const Text(
                          'Guardar todos los archivos sin conexión',
                          style: TextStyle(color: Color(0xFF8AB4F8), fontSize: 13.5, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ],
              ),
            ),
          ),

          // 2. Expandable / Draggable Bottom Sheet "Tu trabajo" (Image Uploaded by User)
          if (!isMaterial)
            DraggableScrollableSheet(
            controller: _sheetController,
            initialChildSize: collapsedSize,
            minChildSize: collapsedSize,
            maxChildSize: 0.92,
            snap: true,
            snapSizes: [collapsedSize, 0.92],
            builder: (context, scrollController) {
              final bool isExpanded = _currentSheetSize > 0.35;

              return Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1E2024),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      offset: const Offset(0, -4),
                      blurRadius: 18,
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  controller: scrollController,
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + bottomInset),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Pull handle bar (Tappable to expand / collapse)
                      Center(
                        child: GestureDetector(
                          onTap: _toggleSheet,
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6.0),
                            child: Container(
                              width: 38,
                              height: 4.5,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade600,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Header Row: "Tu trabajo" & status / due date
                      GestureDetector(
                        onTap: _toggleSheet,
                        behavior: HitTestBehavior.opaque,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Tu trabajo',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (isDelivered)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.green.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isGraded ? 'Calificada: $nota/100' : 'Entregada',
                                  style: const TextStyle(color: Colors.greenAccent, fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              )
                            else
                              Text(
                                dueDateStr,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // EXPANDED VIEW CONTENT (Matching User's Screenshot)
                      // Section: Archivos adjuntos
                      const Text(
                        'Archivos adjuntos',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      if (_isUploadingWork)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24.0),
                          child: Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF8AB4F8))),
                                SizedBox(width: 12),
                                Text('Subiendo archivo adjunto...', style: TextStyle(color: Colors.white70, fontSize: 13)),
                              ],
                            ),
                          ),
                        )
                      else if (_uploadedFileId != null)
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF2A2D32),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _openFilePreviewOrDownload(_uploadedFileId!, _uploadedFileName ?? 'Archivo adjunto'),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                child: Row(
                                  children: [
                                    const Icon(Icons.insert_drive_file_rounded, color: Color(0xFF8AB4F8)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _uploadedFileName ?? 'Archivo adjunto',
                                            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          const Text(
                                            'Toca para previsualizar',
                                            style: TextStyle(color: Colors.white54, fontSize: 11),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!isDelivered)
                                      IconButton(
                                        icon: const Icon(Icons.close_rounded, color: Colors.redAccent, size: 20),
                                        onPressed: () {
                                          setState(() {
                                            _uploadedFileId = null;
                                            _uploadedFileName = null;
                                          });
                                        },
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        // Empty state mascot (Dog with ball & game controller from user's screenshot)
                        Center(
                          child: Column(
                            children: [
                              const SizedBox(height: 12),
                              CustomPaint(
                                size: const Size(120, 100),
                                painter: DogMascotPainter(),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'No se subieron archivos adjuntos.',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),

                      const SizedBox(height: 24),

                      // Section: Comentarios privados
                      const Text(
                        'Comentarios privados',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),

                      if (_loadingPrivateComments)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.0),
                          child: LinearProgressIndicator(color: Color(0xFF8AB4F8)),
                        )
                      else if (_privateComments.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: Text(
                            'No hay comentarios',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13.5),
                          ),
                        )
                      else ...[
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _privateComments.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            final c = _privateComments[idx];
                            return Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2A2D32),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c['autor_nombre'] ?? 'Usuario',
                                    style: const TextStyle(color: Color(0xFF8AB4F8), fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    c['mensaje'] ?? '',
                                    style: const TextStyle(color: Colors.white, fontSize: 13),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                      ],

                      // Private comment input (Pill shape matching screenshot)
                      Container(
                        margin: const EdgeInsets.only(top: 8, bottom: 24),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Row(
                          children: [
                            const SizedBox(width: 18),
                            Expanded(
                              child: TextField(
                                controller: _privateCommentCtrl,
                                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                decoration: InputDecoration(
                                  hintText: 'Agregar comentario para $teacherName...',
                                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13.5),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.send_outlined, color: Colors.white70, size: 20),
                              onPressed: _sendPrivateComment,
                            ),
                            const SizedBox(width: 6),
                          ],
                        ),
                      ),

                      // Action Buttons at Bottom
                      // 1. "+ Agregar trabajo" (Soft blue pill button matching screenshot)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFA8C7FA),
                            foregroundColor: const Color(0xFF041E49),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                            elevation: 0,
                          ),
                          icon: const Icon(Icons.add, size: 20, color: Color(0xFF041E49)),
                          label: const Text(
                            'Agregar trabajo',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF041E49)),
                          ),
                          onPressed: _isUploadingWork ? null : _pickAndUploadWorkFile,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 2. "Marcar como completada" / "Anular entrega" (Dark outline button matching screenshot)
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.white24),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                          ),
                          onPressed: _submitOrToggleDelivery,
                          child: Text(
                            isDelivered ? 'Anular entrega' : 'Marcar como completada',
                            style: const TextStyle(color: Color(0xFFA8C7FA), fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      SizedBox(height: bottomInset + 16),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Custom painter for the Classroom Dog Mascot with basketball & handheld console
class DogMascotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);

    final linePaint = Paint()
      ..color = const Color(0xFF4B5563)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillDarkGrey = Paint()
      ..color = const Color(0xFF6B7280)
      ..style = PaintingStyle.fill;

    final fillLight = Paint()
      ..color = const Color(0xFFD1D5DB)
      ..style = PaintingStyle.fill;

    // Basketball (behind console and under paw)
    final ballCenter = Offset(center.dx - 6, center.dy + 8);
    const ballRadius = 24.0;
    canvas.drawCircle(ballCenter, ballRadius, fillDarkGrey);
    canvas.drawCircle(ballCenter, ballRadius, linePaint);
    // Curved seams
    canvas.drawLine(Offset(ballCenter.dx - 24, ballCenter.dy), Offset(ballCenter.dx + 24, ballCenter.dy), linePaint);
    final arcRect = Rect.fromCircle(center: Offset(ballCenter.dx + 10, ballCenter.dy), radius: 22);
    canvas.drawArc(arcRect, 1.4, 3.14, false, linePaint);

    // Dog body
    final dogBody = Path()
      ..moveTo(ballCenter.dx + 12, ballCenter.dy + 20)
      ..quadraticBezierTo(ballCenter.dx + 35, ballCenter.dy + 12, ballCenter.dx + 36, ballCenter.dy - 12)
      ..quadraticBezierTo(ballCenter.dx + 30, ballCenter.dy - 35, ballCenter.dx + 8, ballCenter.dy - 28)
      ..lineTo(ballCenter.dx - 2, ballCenter.dy - 8)
      ..close();
    canvas.drawPath(dogBody, fillLight);
    canvas.drawPath(dogBody, linePaint);

    // Dog head
    final dogHead = Path()
      ..moveTo(ballCenter.dx - 4, ballCenter.dy - 32)
      ..quadraticBezierTo(ballCenter.dx - 14, ballCenter.dy - 44, ballCenter.dx - 34, ballCenter.dy - 38)
      ..quadraticBezierTo(ballCenter.dx - 42, ballCenter.dy - 32, ballCenter.dx - 36, ballCenter.dy - 22)
      ..lineTo(ballCenter.dx - 4, ballCenter.dy - 18)
      ..close();
    canvas.drawPath(dogHead, fillLight);
    canvas.drawPath(dogHead, linePaint);

    // Ear
    final ear = Path()
      ..moveTo(ballCenter.dx - 10, ballCenter.dy - 40)
      ..quadraticBezierTo(ballCenter.dx + 8, ballCenter.dy - 34, ballCenter.dx + 12, ballCenter.dy - 12)
      ..quadraticBezierTo(ballCenter.dx + 2, ballCenter.dy - 18, ballCenter.dx - 4, ballCenter.dy - 32)
      ..close();
    canvas.drawPath(ear, fillDarkGrey);
    canvas.drawPath(ear, linePaint);

    // Nose
    canvas.drawCircle(Offset(ballCenter.dx - 36, ballCenter.dy - 36), 2.8, fillDarkGrey);
    // Eye
    canvas.drawCircle(Offset(ballCenter.dx - 18, ballCenter.dy - 34), 2.2, fillDarkGrey);

    // Paw resting on basketball
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(ballCenter.dx - 10, ballCenter.dy - 12, 16, 22), const Radius.circular(8)),
      fillLight,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(ballCenter.dx - 10, ballCenter.dy - 12, 16, 22), const Radius.circular(8)),
      linePaint,
    );

    // Handheld console / gadget in front
    final consoleRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(ballCenter.dx - 34, ballCenter.dy + 4, 38, 20),
      const Radius.circular(10),
    );
    final consolePaint = Paint()..color = Colors.white;
    final screenPaint = Paint()..color = const Color(0xFF93C5FD);
    canvas.drawRRect(consoleRect, consolePaint);
    canvas.drawRRect(consoleRect, linePaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(ballCenter.dx - 26, ballCenter.dy + 7, 22, 14), const Radius.circular(3)),
      screenPaint,
    );
    // Controller D-pad & action dots
    canvas.drawCircle(Offset(ballCenter.dx - 30, ballCenter.dy + 14), 1.8, linePaint);
    canvas.drawCircle(Offset(ballCenter.dx - 2, ballCenter.dy + 14), 1.8, linePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
