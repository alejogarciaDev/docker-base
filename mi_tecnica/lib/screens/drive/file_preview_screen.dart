import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class FilePreviewScreen extends StatelessWidget {
  final String fileName;
  final String fileUrl;

  const FilePreviewScreen({
    super.key,
    required this.fileName,
    required this.fileUrl,
  });

  bool _isImage() {
    final lower = fileName.toLowerCase();
    return lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp');
  }

  @override
  Widget build(BuildContext context) {
    final isImg = _isImage();
    return Scaffold(
      appBar: AppBar(
        title: Text(fileName),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_browser_rounded),
            onPressed: () async {
              final uri = Uri.parse(fileUrl);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('No se pudo abrir el enlace')),
                );
              }
            },
            tooltip: 'Abrir en Navegador',
          ),
        ],
      ),
      body: Center(
        child: isImg
            ? InteractiveViewer(
                child: Image.network(
                  fileUrl,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return const CircularProgressIndicator();
                  },
                  errorBuilder: (context, error, stackTrace) {
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.broken_image_rounded, size: 64, color: Colors.grey),
                        const SizedBox(height: 12),
                        Text('Error al cargar imagen: $error'),
                      ],
                    );
                  },
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.insert_drive_file_rounded,
                      size: 100,
                      color: Colors.blueGrey,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      fileName,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Este tipo de archivo no se puede previsualizar directamente en la app.',
                      style: TextStyle(color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse(fileUrl);
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Descargar / Abrir Archivo'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
