import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/auth_provider.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/school_theme.dart';
import '../drive/file_preview_screen.dart';

class CarpetasScreen extends StatefulWidget {
  const CarpetasScreen({super.key});

  @override
  State<CarpetasScreen> createState() => _CarpetasScreenState();
}

class _CarpetasScreenState extends State<CarpetasScreen> {
  List<dynamic> _myFolders = [];
  bool _isLoadingFolders = false;

  final _newFolderNameController = TextEditingController();
  final _shareUserController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadFolders();
  }

  @override
  void dispose() {
    _newFolderNameController.dispose();
    _shareUserController.dispose();
    super.dispose();
  }

  Future<void> _loadFolders() async {
    if (!mounted) return;
    setState(() {
      _isLoadingFolders = true;
    });
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final apiUrl = auth.currentSchool?.apiUrl;
      final token = auth.schoolToken;
      if (apiUrl != null && token != null) {
        final res = await ApiClient.getSchoolData(apiUrl, '/drive/my-folders', token);
        if (mounted) {
          setState(() {
            _myFolders = res;
          });
        }
      }
    } catch (e) {
      debugPrint('Error al cargar carpetas: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingFolders = false;
        });
      }
    }
  }

  void _showCreateFolderDialog(Color primaryColor) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Crear Nueva Carpeta'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _newFolderNameController,
                decoration: const InputDecoration(labelText: 'Nombre de la carpeta'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
              onPressed: () {
                if (_newFolderNameController.text.trim().isEmpty) return;
                setState(() {
                  _myFolders.add({
                    "name": _newFolderNameController.text.trim(),
                    "files": [],
                    "shared_with": []
                  });
                });
                Navigator.pop(context);
                _newFolderNameController.clear();
              },
              child: const Text('Crear'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _pickAndUploadFile(Map<String, dynamic> folder, Color primaryColor) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles();
      if (result != null && result.files.single.path != null) {
        String filePath = result.files.single.path!;
        String fileName = result.files.single.name;
        
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            content: Row(
              children: [
                CircularProgressIndicator(color: primaryColor),
                const SizedBox(width: 20),
                const Text("Subiendo archivo..."),
              ],
            ),
          ),
        );

        final auth = Provider.of<AuthProvider>(context, listen: false);
        final apiUrl = auth.currentSchool?.apiUrl;
        final token = auth.schoolToken;

        if (apiUrl == null || token == null) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error: No hay conexión.')));
          return;
        }

        var uri = Uri.parse('$apiUrl/drive/upload');
        var request = http.MultipartRequest('POST', uri);
        request.headers['Authorization'] = 'Bearer $token';
        request.fields['folder'] = folder['name'];
        request.files.add(await http.MultipartFile.fromPath('file', filePath));

        var response = await request.send();
        Navigator.pop(context); // Close loading dialog

        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Archivo $fileName subido con éxito')));
          _loadFolders(); // Reload to fetch live presigned urls
        } else {
          final resStr = await response.stream.bytesToString();
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al subir: $resStr')));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error de selección: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final primaryColor = auth.getPrimaryColor();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? SchoolTheme.bgDark : const Color(0xFFF3F4F6),
      appBar: AppBar(
        backgroundColor: isDark ? SchoolTheme.surfaceDark : primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            color: isDark ? SchoolTheme.borderSubtle : Colors.black12,
            height: 1,
          ),
        ),
        title: const Text('Mis Archivos (Drive)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadFolders,
          ),
        ],
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: SchoolTheme.bottomInset(context) > 0 ? 8 : 0),
        child: FloatingActionButton(
          backgroundColor: SchoolTheme.electricBlue,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          onPressed: () => _showCreateFolderDialog(primaryColor),
          child: const Icon(Icons.create_new_folder_rounded),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: _isLoadingFolders
            ? Center(child: CircularProgressIndicator(color: isDark ? SchoolTheme.electricCyan : primaryColor))
            : _myFolders.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.cloud_queue_rounded,
                          size: 54,
                          color: isDark ? Colors.white24 : Colors.grey.withOpacity(0.4),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No hay carpetas. Creá una para subir tus archivos.',
                          style: TextStyle(
                            color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.only(
                      left: 16.0,
                      right: 16.0,
                      top: 16.0,
                      bottom: SchoolTheme.safeBottomPadding(context, extra: 84),
                    ),
                    itemCount: _myFolders.length,
                    itemBuilder: (context, index) {
                      final folder = Map<String, dynamic>.from(_myFolders[index]);
                      return _buildFolderCard(folder, primaryColor);
                    },
                  ),
      ),
    );
  }

  Widget _buildFolderCard(Map<String, dynamic> folder, Color primaryColor) {
    final name = folder['name'] as String;
    final List<dynamic> files = folder['files'] ?? [];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: SchoolTheme.cardDecoration(isDark: isDark),
      child: ExpansionTile(
        shape: const RoundedRectangleBorder(side: BorderSide.none),
        collapsedShape: const RoundedRectangleBorder(side: BorderSide.none),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.amber.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.folder_rounded, color: Colors.amber, size: 24),
        ),
        title: Text(
          name,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isDark ? SchoolTheme.textPrimary : Colors.black87,
          ),
        ),
        subtitle: Text(
          '${files.length} archivos',
          style: TextStyle(
            fontSize: 12,
            color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
          ),
        ),
        trailing: IconButton(
          icon: Icon(Icons.upload_file_rounded, color: isDark ? SchoolTheme.electricCyan : primaryColor),
          onPressed: () => _pickAndUploadFile(folder, primaryColor),
          tooltip: 'Subir archivo',
        ),
        children: [
          if (files.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14.0),
              child: Text(
                'Esta carpeta está vacía.',
                style: TextStyle(
                  color: isDark ? SchoolTheme.textMuted : Colors.grey,
                  fontSize: 13,
                ),
              ),
            )
          else
            ...files.map((fileMap) {
              final fileName = fileMap is Map ? (fileMap['name'] as String? ?? '') : fileMap.toString();
              final fileUrl = fileMap is Map ? (fileMap['url'] as String? ?? '') : '';
              return ListTile(
                leading: const Icon(Icons.insert_drive_file_rounded, color: SchoolTheme.electricCyan, size: 20),
                title: Text(
                  fileName,
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove_red_eye_rounded, size: 20),
                      color: isDark ? SchoolTheme.textSecondary : Colors.blueGrey,
                      onPressed: () {
                        if (fileUrl.isNotEmpty) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => FilePreviewScreen(
                                fileName: fileName,
                                fileUrl: fileUrl,
                              ),
                            ),
                          );
                        }
                      },
                      tooltip: 'Previsualizar',
                    ),
                    IconButton(
                      icon: const Icon(Icons.download_rounded, size: 20),
                      color: isDark ? SchoolTheme.textSecondary : Colors.blueGrey,
                      onPressed: () async {
                        if (fileUrl.isNotEmpty) {
                          final uri = Uri.parse(fileUrl);
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          }
                        }
                      },
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
