import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/school_theme.dart';

class PanolScreen extends StatefulWidget {
  const PanolScreen({super.key});

  @override
  State<PanolScreen> createState() => _PanolScreenState();
}

class _PanolScreenState extends State<PanolScreen> {
  bool _isLoading = true;
  List<dynamic> _loans = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchLoans();
  }

  Future<void> _fetchLoans() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final school = authProvider.currentSchool;
    final token = authProvider.schoolToken;

    if (school == null || school.apiUrl == null || token == null) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Configuración de la escuela no disponible';
      });
      return;
    }

    try {
      final data = await ApiClient.getSchoolData(school.apiUrl!, '/loans/', token);
      setState(() {
        _loans = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final primaryColor = authProvider.getPrimaryColor();
    final secondaryColor = authProvider.getSecondaryColor();

    return Scaffold(
      backgroundColor: const Color(0xFF131314),
      appBar: AppBar(
        backgroundColor: const Color(0xFF131314),
        foregroundColor: Colors.white,
        title: const Text('Pañol de Herramientas', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchLoans,
          )
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(secondaryColor),
              ),
            )
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline_rounded, size: 60, color: Colors.redAccent.withOpacity(0.8)),
                        const SizedBox(height: 16),
                        Text(
                          'No se pudieron cargar los datos',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _errorMessage!,
                          style: TextStyle(color: Colors.white.withOpacity(0.6)),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: _fetchLoans,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Reintentar'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: secondaryColor,
                            foregroundColor: Colors.black87,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : _loans.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.inventory_2_outlined, size: 64, color: Colors.white.withOpacity(0.2)),
                          const SizedBox(height: 16),
                          Text(
                            'Sin préstamos registrados',
                            style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 16),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, SchoolTheme.safeBottomPadding(context, extra: 36)),
                      itemCount: _loans.length,
                      itemBuilder: (context, index) {
                        final loan = _loans[index];
                        final description = loan['description_loan'] ?? 'Sin descripción';
                        final quantity = loan['quantity'] ?? 1;
                        final status = loan['status'] ?? 'active';
                        final isActive = status == 'active';
                        
                        // Parse date
                        String dateStr = 'Fecha desconocida';
                        if (loan['borrowed_at'] != null) {
                          try {
                            final date = DateTime.parse(loan['borrowed_at'] as String);
                            dateStr = '${date.day}/${date.month}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                          } catch (_) {}
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: const Color(0xFF1E2024),
                            border: Border.all(
                              color: isActive
                                  ? secondaryColor.withOpacity(0.4)
                                  : Colors.white12,
                              width: isActive ? 1.5 : 1,
                            ),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            leading: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: (isActive ? secondaryColor : Colors.grey).withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isActive ? Icons.construction_rounded : Icons.task_alt_rounded,
                                color: isActive ? secondaryColor : Colors.greenAccent,
                              ),
                            ),
                            title: Text(
                              'Préstamo #${loan['id']}',
                              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                Text(
                                  description,
                                  style: TextStyle(color: Colors.white.withOpacity(0.8)),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Cantidad: $quantity | $dateStr',
                                  style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.5)),
                                ),
                              ],
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: (isActive ? Colors.orange : Colors.green).withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                isActive ? 'Activo' : 'Devuelto',
                                style: TextStyle(
                                  color: isActive ? Colors.orangeAccent : Colors.greenAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
      ),
    );
  }
}
