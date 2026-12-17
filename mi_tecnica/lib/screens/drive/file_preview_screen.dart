import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../../providers/auth_provider.dart';
import '../../core/theme/school_theme.dart';

class FilePreviewScreen extends StatefulWidget {
  final String fileName;
  final String fileUrl;
  final String? token;

  const FilePreviewScreen({
    super.key,
    required this.fileName,
    required this.fileUrl,
    this.token,
  });

  @override
  State<FilePreviewScreen> createState() => _FilePreviewScreenState();
}

enum _PreviewType { image, video, model3d, text, generic }

class _FilePreviewScreenState extends State<FilePreviewScreen> {
  late _PreviewType _previewType;
  bool _isLoading = true;
  String? _errorMessage;

  // Video state
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;

  // Text state
  String? _textContent;

  // 3D Model state
  _Model3DData? _model3d;
  double _rotX = -0.5;
  double _rotY = 0.6;
  double _zoom = 1.0;
  bool _isWireframe = false;

  @override
  void initState() {
    super.initState();
    _previewType = _detectPreviewType(widget.fileName);
    _loadFile();
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  _PreviewType _detectPreviewType(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.bmp')) {
      return _PreviewType.image;
    }
    if (lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.avi')) {
      return _PreviewType.video;
    }
    if (lower.endsWith('.stl') || lower.endsWith('.obj')) {
      return _PreviewType.model3d;
    }
    if (lower.endsWith('.txt') ||
        lower.endsWith('.csv') ||
        lower.endsWith('.json') ||
        lower.endsWith('.py') ||
        lower.endsWith('.dart') ||
        lower.endsWith('.c') ||
        lower.endsWith('.cpp') ||
        lower.endsWith('.h') ||
        lower.endsWith('.html') ||
        lower.endsWith('.css') ||
        lower.endsWith('.js') ||
        lower.endsWith('.md') ||
        lower.endsWith('.log') ||
        lower.endsWith('.xml') ||
        lower.endsWith('.yaml') ||
        lower.endsWith('.yml') ||
        lower.endsWith('.sh') ||
        lower.endsWith('.sql')) {
      return _PreviewType.text;
    }
    return _PreviewType.generic;
  }

  Future<void> _loadFile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final token = widget.token ?? auth.schoolToken ?? '';
    final headers = <String, String>{};
    if (token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    try {
      if (_previewType == _PreviewType.image) {
        // Image loaded by NetworkImage
        setState(() => _isLoading = false);
      } else if (_previewType == _PreviewType.video) {
        final uri = Uri.parse(widget.fileUrl);
        _videoController = VideoPlayerController.networkUrl(
          uri,
          httpHeaders: headers,
        );
        await _videoController!.initialize();
        _videoController!.setLooping(true);
        setState(() {
          _isVideoInitialized = true;
          _isLoading = false;
        });
        _videoController!.play();
      } else if (_previewType == _PreviewType.text) {
        final res = await http.get(Uri.parse(widget.fileUrl), headers: headers);
        if (res.statusCode == 200) {
          setState(() {
            _textContent = utf8.decode(res.bodyBytes, allowMalformed: true);
            _isLoading = false;
          });
        } else {
          throw Exception('Código de respuesta: ${res.statusCode}');
        }
      } else if (_previewType == _PreviewType.model3d) {
        final res = await http.get(Uri.parse(widget.fileUrl), headers: headers);
        if (res.statusCode == 200) {
          final bytes = res.bodyBytes;
          final lower = widget.fileName.toLowerCase();
          _Model3DData model;
          if (lower.endsWith('.stl')) {
            model = _parseSTL(bytes);
          } else {
            model = _parseOBJ(utf8.decode(bytes, allowMalformed: true));
          }
          setState(() {
            _model3d = model;
            _isLoading = false;
          });
        } else {
          throw Exception('Código de respuesta: ${res.statusCode}');
        }
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // --- STL & OBJ Parsers ---
  _Model3DData _parseSTL(Uint8List bytes) {
    // Check if ASCII STL (starts with "solid" and has facet within first 1024 bytes)
    bool isAscii = false;
    if (bytes.length > 5) {
      final headerStr = String.fromCharCodes(bytes.sublist(0, math.min(bytes.length, 512))).toLowerCase();
      if (headerStr.startsWith('solid') && headerStr.contains('facet')) {
        isAscii = true;
      }
    }

    if (isAscii) {
      return _parseAsciiSTL(utf8.decode(bytes, allowMalformed: true));
    } else {
      return _parseBinarySTL(bytes);
    }
  }

  _Model3DData _parseBinarySTL(Uint8List bytes) {
    if (bytes.length < 84) {
      throw Exception('Archivo STL demasiado pequeño o corrupto');
    }
    final byteData = ByteData.sublistView(bytes);
    final triangleCount = byteData.getUint32(80, Endian.little);

    final List<_Triangle> triangles = [];
    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    double minZ = double.infinity, maxZ = -double.infinity;

    int offset = 84;
    final maxTriangles = math.min(triangleCount, 60000); // Guard limit for smooth mobile rendering

    for (int i = 0; i < maxTriangles && offset + 50 <= bytes.length; i++) {
      // Normal vector
      final nx = byteData.getFloat32(offset, Endian.little);
      final ny = byteData.getFloat32(offset + 4, Endian.little);
      final nz = byteData.getFloat32(offset + 8, Endian.little);

      // Vertex 1
      final v1x = byteData.getFloat32(offset + 12, Endian.little);
      final v1y = byteData.getFloat32(offset + 16, Endian.little);
      final v1z = byteData.getFloat32(offset + 20, Endian.little);

      // Vertex 2
      final v2x = byteData.getFloat32(offset + 24, Endian.little);
      final v2y = byteData.getFloat32(offset + 28, Endian.little);
      final v2z = byteData.getFloat32(offset + 32, Endian.little);

      // Vertex 3
      final v3x = byteData.getFloat32(offset + 36, Endian.little);
      final v3y = byteData.getFloat32(offset + 40, Endian.little);
      final v3z = byteData.getFloat32(offset + 44, Endian.little);

      // Update bounds
      for (final v in [
        [v1x, v1y, v1z],
        [v2x, v2y, v2z],
        [v3x, v3y, v3z]
      ]) {
        if (v[0] < minX) minX = v[0];
        if (v[0] > maxX) maxX = v[0];
        if (v[1] < minY) minY = v[1];
        if (v[1] > maxY) maxY = v[1];
        if (v[2] < minZ) minZ = v[2];
        if (v[2] > maxZ) maxZ = v[2];
      }

      triangles.add(_Triangle(
        v1: _Vec3(v1x, v1y, v1z),
        v2: _Vec3(v2x, v2y, v2z),
        v3: _Vec3(v3x, v3y, v3z),
        normal: _Vec3(nx, ny, nz),
      ));

      offset += 50; // 48 bytes floats + 2 bytes attribute
    }

    return _normalizeModel(triangles, minX, maxX, minY, maxY, minZ, maxZ, triangleCount);
  }

  _Model3DData _parseAsciiSTL(String content) {
    final List<_Triangle> triangles = [];
    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    double minZ = double.infinity, maxZ = -double.infinity;

    final lines = content.split('\n');
    _Vec3? currentNormal;
    final List<_Vec3> currentVertices = [];

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.startsWith('facet normal')) {
        final parts = line.split(RegExp(r'\s+'));
        if (parts.length >= 4) {
          currentNormal = _Vec3(
            double.tryParse(parts[2]) ?? 0,
            double.tryParse(parts[3]) ?? 0,
            double.tryParse(parts[4]) ?? 0,
          );
        }
        currentVertices.clear();
      } else if (line.startsWith('vertex')) {
        final parts = line.split(RegExp(r'\s+'));
        if (parts.length >= 4) {
          final x = double.tryParse(parts[1]) ?? 0;
          final y = double.tryParse(parts[2]) ?? 0;
          final z = double.tryParse(parts[3]) ?? 0;

          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
          if (z < minZ) minZ = z;
          if (z > maxZ) maxZ = z;

          currentVertices.add(_Vec3(x, y, z));
        }
      } else if (line.startsWith('endfacet')) {
        if (currentVertices.length == 3) {
          triangles.add(_Triangle(
            v1: currentVertices[0],
            v2: currentVertices[1],
            v3: currentVertices[2],
            normal: currentNormal ?? _Vec3(0, 0, 1),
          ));
        }
        currentVertices.clear();
      }
      if (triangles.length >= 60000) break;
    }

    return _normalizeModel(triangles, minX, maxX, minY, maxY, minZ, maxZ, triangles.length);
  }

  _Model3DData _parseOBJ(String content) {
    final List<_Vec3> rawVertices = [];
    final List<_Triangle> triangles = [];
    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    double minZ = double.infinity, maxZ = -double.infinity;

    final lines = content.split('\n');
    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.startsWith('v ')) {
        final parts = line.split(RegExp(r'\s+'));
        if (parts.length >= 4) {
          final x = double.tryParse(parts[1]) ?? 0;
          final y = double.tryParse(parts[2]) ?? 0;
          final z = double.tryParse(parts[3]) ?? 0;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
          if (z < minZ) minZ = z;
          if (z > maxZ) maxZ = z;
          rawVertices.add(_Vec3(x, y, z));
        }
      } else if (line.startsWith('f ')) {
        final parts = line.split(RegExp(r'\s+')).sublist(1);
        final List<int> faceIndices = [];
        for (final p in parts) {
          final sub = p.split('/')[0];
          final idx = int.tryParse(sub);
          if (idx != null) {
            faceIndices.add(idx > 0 ? idx - 1 : rawVertices.length + idx);
          }
        }
        // Triangulate convex polygons (e.g. quads 0-1-2 and 0-2-3)
        for (int i = 1; i + 1 < faceIndices.length; i++) {
          final i0 = faceIndices[0];
          final i1 = faceIndices[i];
          final i2 = faceIndices[i + 1];
          if (i0 < rawVertices.length && i1 < rawVertices.length && i2 < rawVertices.length) {
            final v1 = rawVertices[i0];
            final v2 = rawVertices[i1];
            final v3 = rawVertices[i2];
            // Compute face normal
            final e1 = _Vec3(v2.x - v1.x, v2.y - v1.y, v2.z - v1.z);
            final e2 = _Vec3(v3.x - v1.x, v3.y - v1.y, v3.z - v1.z);
            final norm = _Vec3(
              e1.y * e2.z - e1.z * e2.y,
              e1.z * e2.x - e1.x * e2.z,
              e1.x * e2.y - e1.y * e2.x,
            ).normalized();

            triangles.add(_Triangle(v1: v1, v2: v2, v3: v3, normal: norm));
          }
        }
      }
      if (triangles.length >= 60000) break;
    }

    return _normalizeModel(triangles, minX, maxX, minY, maxY, minZ, maxZ, triangles.length);
  }

  _Model3DData _normalizeModel(
    List<_Triangle> triangles,
    double minX,
    double maxX,
    double minY,
    double maxY,
    double minZ,
    double maxZ,
    int totalCount,
  ) {
    final centerX = (minX + maxX) / 2;
    final centerY = (minY + maxY) / 2;
    final centerZ = (minZ + maxZ) / 2;

    final spanX = (maxX - minX).abs();
    final spanY = (maxY - minY).abs();
    final spanZ = (maxZ - minZ).abs();
    final maxSpan = math.max(spanX, math.max(spanY, spanZ));
    final scale = maxSpan > 0 ? 2.0 / maxSpan : 1.0;

    final normalizedTriangles = triangles.map((t) {
      return _Triangle(
        v1: _Vec3((t.v1.x - centerX) * scale, (t.v1.y - centerY) * scale, (t.v1.z - centerZ) * scale),
        v2: _Vec3((t.v2.x - centerX) * scale, (t.v2.y - centerY) * scale, (t.v2.z - centerZ) * scale),
        v3: _Vec3((t.v3.x - centerX) * scale, (t.v3.y - centerY) * scale, (t.v3.z - centerZ) * scale),
        normal: t.normal.normalized(),
      );
    }).toList();

    return _Model3DData(
      triangles: normalizedTriangles,
      totalTriangles: totalCount,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131314),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E2024),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.fileName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              _getTypeLabel(),
              style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.6)),
            ),
          ],
        ),
        actions: [
          if (_previewType == _PreviewType.model3d && _model3d != null) ...[
            IconButton(
              icon: Icon(_isWireframe ? Icons.blur_on_rounded : Icons.view_in_ar_rounded),
              tooltip: _isWireframe ? 'Modo Sólido' : 'Modo Alambre (Wireframe)',
              onPressed: () => setState(() => _isWireframe = !_isWireframe),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Restablecer vista',
              onPressed: () => setState(() {
                _rotX = -0.5;
                _rotY = 0.6;
                _zoom = 1.0;
              }),
            ),
          ],
          IconButton(
            icon: const Icon(Icons.open_in_browser_rounded),
            tooltip: 'Abrir / Descargar',
            onPressed: () async {
              final uri = Uri.parse(widget.fileUrl);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              } else {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('No se pudo abrir el enlace')),
                  );
                }
              }
            },
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  String _getTypeLabel() {
    switch (_previewType) {
      case _PreviewType.image:
        return 'Imagen';
      case _PreviewType.video:
        return 'Video';
      case _PreviewType.model3d:
        return 'Modelo 3D (${widget.fileName.split('.').last.toUpperCase()})';
      case _PreviewType.text:
        return 'Archivo de Texto / Código';
      case _PreviewType.generic:
        return 'Documento / Archivo';
    }
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: Color(0xFF1967D2)),
            const SizedBox(height: 16),
            Text(
              'Cargando ${widget.fileName}...',
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, size: 56, color: Colors.redAccent),
              const SizedBox(height: 14),
              Text(
                'No se pudo previsualizar',
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1967D2), foregroundColor: Colors.white),
                onPressed: _loadFile,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    switch (_previewType) {
      case _PreviewType.image:
        return _buildImageViewer();
      case _PreviewType.video:
        return _buildVideoViewer();
      case _PreviewType.model3d:
        return _buildModel3DViewer();
      case _PreviewType.text:
        return _buildTextViewer();
      case _PreviewType.generic:
        return _buildGenericViewer();
    }
  }

  // 1. Image Viewer (Pinch to zoom)
  Widget _buildImageViewer() {
    return Center(
      child: InteractiveViewer(
        minScale: 0.5,
        maxScale: 4.0,
        child: Image.network(
          widget.fileUrl,
          headers: (widget.token != null && widget.token!.isNotEmpty)
              ? {'Authorization': 'Bearer ${widget.token}'}
              : null,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const Center(child: CircularProgressIndicator(color: Color(0xFF1967D2)));
          },
          errorBuilder: (context, error, stackTrace) {
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.broken_image_rounded, size: 64, color: Colors.grey),
                const SizedBox(height: 12),
                Text('Error al cargar imagen: $error', style: const TextStyle(color: Colors.white70)),
              ],
            );
          },
        ),
      ),
    );
  }

  // 2. Video Viewer
  Widget _buildVideoViewer() {
    if (_videoController == null || !_isVideoInitialized) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF1967D2)));
    }

    final isPlaying = _videoController!.value.isPlaying;

    return Column(
      children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: _videoController!.value.aspectRatio,
              child: VideoPlayer(_videoController!),
            ),
          ),
        ),
        // Video Controls Bar
        Container(
          padding: EdgeInsets.fromLTRB(16, 12, 16, SchoolTheme.safeBottomPadding(context, extra: 16)),
          color: const Color(0xFF1E2024),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VideoProgressIndicator(
                _videoController!,
                allowScrubbing: true,
                colors: const VideoProgressColors(
                  playedColor: Color(0xFF1967D2),
                  bufferedColor: Colors.white24,
                  backgroundColor: Colors.white12,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 30),
                    onPressed: () {
                      setState(() {
                        isPlaying ? _videoController!.pause() : _videoController!.play();
                      });
                    },
                  ),
                  ValueListenableBuilder(
                    valueListenable: _videoController!,
                    builder: (context, VideoPlayerValue val, child) {
                      final pos = val.position;
                      final dur = val.duration;
                      final posStr = '${pos.inMinutes}:${(pos.inSeconds % 60).toString().padLeft(2, '0')}';
                      final durStr = '${dur.inMinutes}:${(dur.inSeconds % 60).toString().padLeft(2, '0')}';
                      return Text('$posStr / $durStr', style: const TextStyle(color: Colors.white70, fontSize: 13));
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.replay_10_rounded, color: Colors.white70),
                    onPressed: () {
                      final current = _videoController!.value.position;
                      _videoController!.seekTo(current - const Duration(seconds: 10));
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 3. 3D Model Viewer (Interactive Gesture Rotation & Zoom)
  Widget _buildModel3DViewer() {
    if (_model3d == null || _model3d!.triangles.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.view_in_ar_rounded, size: 64, color: Colors.white38),
            const SizedBox(height: 12),
            const Text('No se pudieron leer triángulos 3D del archivo', style: TextStyle(color: Colors.white70)),
          ],
        ),
      );
    }

    return Stack(
      children: [
        // Gesture Detector for 3D Camera Orbit
        GestureDetector(
          onScaleUpdate: (details) {
            setState(() {
              if (details.pointerCount == 1) {
                // Rotation
                _rotY += details.focalPointDelta.dx * 0.012;
                _rotX -= details.focalPointDelta.dy * 0.012;
              } else if (details.pointerCount >= 2) {
                // Pinch zoom
                _zoom = (_zoom * details.scale).clamp(0.4, 4.0);
              }
            });
          },
          child: Container(
            width: double.infinity,
            height: double.infinity,
            color: const Color(0xFF131314),
            child: CustomPaint(
              painter: _Model3DPainter(
                triangles: _model3d!.triangles,
                rotX: _rotX,
                rotY: _rotY,
                zoom: _zoom,
                isWireframe: _isWireframe,
              ),
            ),
          ),
        ),

        // Floating Info & Instruction Card
        Positioned(
          top: 14,
          left: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.touch_app_rounded, size: 14, color: Color(0xFF8AB4F8)),
                    const SizedBox(width: 6),
                    Text(
                      'Arrastra para rotar • Pellizca para zoom',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Triángulos: ${_model3d!.totalTriangles} | ${_isWireframe ? 'Alambre' : 'Sólido'}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 10.5),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // 4. Text / Code Viewer with Line Numbers
  Widget _buildTextViewer() {
    final text = _textContent ?? '';
    final lines = text.split('\n');

    return Container(
      color: const Color(0xFF18191C),
      child: Column(
        children: [
          // Toolbar with copy button
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: const Color(0xFF222428),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${lines.length} líneas • ${text.length} caracteres',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.copy_rounded, size: 16, color: Color(0xFF8AB4F8)),
                  label: const Text('Copiar todo', style: TextStyle(color: Color(0xFF8AB4F8), fontSize: 12)),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Contenido copiado al portapapeles')),
                    );
                  },
                ),
              ],
            ),
          ),
          // Scrollable Code Content
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Line numbers column
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: List.generate(lines.length, (idx) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 14.0),
                          child: Text(
                            '${idx + 1}',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              color: Colors.white.withValues(alpha: 0.35),
                              height: 1.45,
                            ),
                          ),
                        );
                      }),
                    ),
                    // Code content column
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(lines.length, (idx) {
                        return Text(
                          lines[idx].isEmpty ? ' ' : lines[idx],
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            color: Color(0xFFE2E8F0),
                            height: 1.45,
                          ),
                        );
                      }),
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

  // 5. Generic Document Viewer
  Widget _buildGenericViewer() {
    final ext = widget.fileName.split('.').last.toUpperCase();

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: const Color(0xFF1967D2).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF1967D2).withValues(alpha: 0.3)),
              ),
              child: const Center(
                child: Icon(Icons.insert_drive_file_rounded, size: 44, color: Color(0xFF8AB4F8)),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              widget.fileName,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Formato: $ext',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1967D2),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              ),
              onPressed: () async {
                final uri = Uri.parse(widget.fileUrl);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Descargar / Abrir en otra App', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- 3D Model Math & Rendering Engine ----------------
class _Vec3 {
  final double x, y, z;
  const _Vec3(this.x, this.y, this.z);

  _Vec3 normalized() {
    final len = math.sqrt(x * x + y * y + z * z);
    return len > 0 ? _Vec3(x / len, y / len, z / len) : const _Vec3(0, 0, 1);
  }
}

class _Triangle {
  final _Vec3 v1, v2, v3;
  final _Vec3 normal;
  const _Triangle({required this.v1, required this.v2, required this.v3, required this.normal});
}

class _Model3DData {
  final List<_Triangle> triangles;
  final int totalTriangles;
  _Model3DData({required this.triangles, required this.totalTriangles});
}

class _ProjectedTriangle {
  final Offset p1, p2, p3;
  final double depth;
  final Color color;
  _ProjectedTriangle(this.p1, this.p2, this.p3, this.depth, this.color);
}

class _Model3DPainter extends CustomPainter {
  final List<_Triangle> triangles;
  final double rotX;
  final double rotY;
  final double zoom;
  final bool isWireframe;

  _Model3DPainter({
    required this.triangles,
    required this.rotX,
    required this.rotY,
    required this.zoom,
    required this.isWireframe,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (triangles.isEmpty) return;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final scale = math.min(cx, cy) * 0.75 * zoom;

    // Rotation matrices
    final cosY = math.cos(rotY);
    final sinY = math.sin(rotY);
    final cosX = math.cos(rotX);
    final sinX = math.sin(rotX);

    // Directional light vector pointing towards scene: [0.3, 0.5, 0.8] normalized
    const lx = 0.3015;
    const ly = 0.5025;
    const lz = 0.8040;

    _Vec3 rotatePoint(_Vec3 v) {
      // Rotate around Y
      final x1 = v.x * cosY + v.z * sinY;
      final y1 = v.y;
      final z1 = -v.x * sinY + v.z * cosY;

      // Rotate around X
      final x2 = x1;
      final y2 = y1 * cosX - z1 * sinX;
      final z2 = y1 * sinX + z1 * cosX;

      return _Vec3(x2, y2, z2);
    }

    final List<_ProjectedTriangle> projected = [];

    // Base technical CAD colors
    const baseR = 74;
    const baseG = 144;
    const baseB = 226;

    for (final t in triangles) {
      final rv1 = rotatePoint(t.v1);
      final rv2 = rotatePoint(t.v2);
      final rv3 = rotatePoint(t.v3);

      // Rotated normal
      final rn = rotatePoint(t.normal);

      // Backface culling: if normal points away (z < 0), skip for solid mode
      if (!isWireframe && rn.z <= 0) continue;

      // Lighting calculation (diffuse dot product with light vector)
      final dot = (rn.x * lx + rn.y * ly + rn.z * lz).clamp(0.0, 1.0);
      final ambient = 0.35;
      final intensity = (ambient + (1.0 - ambient) * dot).clamp(0.0, 1.0);

      final r = (baseR * intensity).round().clamp(0, 255);
      final g = (baseG * intensity).round().clamp(0, 255);
      final b = (baseB * intensity).round().clamp(0, 255);

      final avgZ = (rv1.z + rv2.z + rv3.z) / 3;

      // 2D projection (invert Y because screen coordinates go down)
      final p1 = Offset(cx + rv1.x * scale, cy - rv1.y * scale);
      final p2 = Offset(cx + rv2.x * scale, cy - rv2.y * scale);
      final p3 = Offset(cx + rv3.x * scale, cy - rv3.y * scale);

      projected.add(_ProjectedTriangle(p1, p2, p3, avgZ, Color.fromARGB(255, r, g, b)));
    }

    // Painter's algorithm: sort by depth (farthest first)
    projected.sort((a, b) => a.depth.compareTo(b.depth));

    if (isWireframe) {
      final wirePaint = Paint()
        ..color = const Color(0xFF60A5FA).withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      for (final pt in projected) {
        final path = Path()
          ..moveTo(pt.p1.dx, pt.p1.dy)
          ..lineTo(pt.p2.dx, pt.p2.dy)
          ..lineTo(pt.p3.dx, pt.p3.dy)
          ..close();
        canvas.drawPath(path, wirePaint);
      }
    } else {
      final solidPaint = Paint()..style = PaintingStyle.fill;
      final edgePaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5;

      for (final pt in projected) {
        solidPaint.color = pt.color;
        final path = Path()
          ..moveTo(pt.p1.dx, pt.p1.dy)
          ..lineTo(pt.p2.dx, pt.p2.dy)
          ..lineTo(pt.p3.dx, pt.p3.dy)
          ..close();
        canvas.drawPath(path, solidPaint);
        canvas.drawPath(path, edgePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Model3DPainter oldDelegate) {
    return oldDelegate.rotX != rotX ||
        oldDelegate.rotY != rotY ||
        oldDelegate.zoom != zoom ||
        oldDelegate.isWireframe != isWireframe ||
        oldDelegate.triangles != triangles;
  }
}
