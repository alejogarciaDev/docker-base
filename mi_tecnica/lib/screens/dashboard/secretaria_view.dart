import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'package:supabase_flutter/supabase_flutter.dart';
import '../../providers/auth_provider.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/school_theme.dart';
import '../drive/file_preview_screen.dart';

class SecretariaView extends StatefulWidget {
  const SecretariaView({super.key});

  @override
  State<SecretariaView> createState() => _SecretariaViewState();
}

class _SecretariaViewState extends State<SecretariaView> {
  bool _isLoading = true;
  String? _errorMessage;

  List<dynamic> _alumnos = [];
  Map<String, dynamic> _metricas = {};

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  String _filterEstadoAcademico = 'todos';
  String _filterEstadoCuenta = 'todos';

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    if (apiUrl.isEmpty || token.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Sesión escolar no configurada o expirada.';
      });
      return;
    }

    try {
      // 1. Cargar métricas
      try {
        final metricasData = await ApiClient.getSchoolMapData(apiUrl, '/secretaria/metricas', token);
        if (mounted) {
          setState(() {
            _metricas = metricasData;
          });
        }
      } catch (e) {
        debugPrint('Aviso: Métricas de secretaría no disponibles o fallback: $e');
      }

      // 2. Cargar lista de alumnos (intenta /secretaria/alumnos, con fallback a /alumnos/)
      List<dynamic> alumnosList = [];
      try {
        alumnosList = await ApiClient.getSchoolData(apiUrl, '/secretaria/alumnos', token);
      } catch (e) {
        debugPrint('Fallback a /alumnos/ tras error en /secretaria/alumnos: $e');
        try {
          alumnosList = await ApiClient.getSchoolData(apiUrl, '/alumnos/', token);
        } catch (err) {
          throw Exception('No se pudo cargar la lista de alumnos: $err');
        }
      }

      // Si no obtuvimos métricas del backend, calcularlas en base al listado
      if (_metricas.isEmpty && alumnosList.isNotEmpty) {
        int total = alumnosList.length;
        int regulares = 0;
        int libres = 0;
        int bloqueadas = 0;
        int activas = 0;
        for (var a in alumnosList) {
          final ac = (a['estado_academico'] ?? 'regular').toString().toLowerCase();
          final cu = (a['estado_cuenta'] ?? 'activa').toString().toLowerCase();
          if (ac == 'regular') regulares++;
          if (ac == 'libre') libres++;
          if (cu == 'bloqueada') bloqueadas++;
          if (cu == 'activa') activas++;
        }
        _metricas = {
          'total_alumnos': total,
          'regulares': regulares,
          'libres': libres,
          'cuentas_bloqueadas': bloqueadas,
          'cuentas_activas': activas,
        };
      }

      if (mounted) {
        setState(() {
          _alumnos = alumnosList;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  List<dynamic> get _filteredAlumnos {
    return _alumnos.where((item) {
      final nombre = '${item['nombre'] ?? ''} ${item['apellido'] ?? ''}'.toLowerCase();
      final dni = (item['dni'] ?? '').toString().toLowerCase();
      final legajo = (item['legajo'] ?? '').toString().toLowerCase();
      final curso = (item['curso'] ?? '').toString().toLowerCase();

      final q = _searchQuery.toLowerCase();
      final matchesQuery = q.isEmpty ||
          nombre.contains(q) ||
          dni.contains(q) ||
          legajo.contains(q) ||
          curso.contains(q);

      final ac = (item['estado_academico'] ?? 'regular').toString().toLowerCase();
      final matchesAcademico = _filterEstadoAcademico == 'todos' || ac == _filterEstadoAcademico;

      final cu = (item['estado_cuenta'] ?? 'activa').toString().toLowerCase();
      final matchesCuenta = _filterEstadoCuenta == 'todos' || cu == _filterEstadoCuenta;

      return matchesQuery && matchesAcademico && matchesCuenta;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = auth.getPrimaryColor();
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: _loadDashboardData,
        color: SchoolTheme.electricCyan,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Encabezado de métricas (KPIs)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeaderBanner(isDark, primaryColor),
                    const SizedBox(height: 12),
                    _buildMetricsGrid(isDark),
                    const SizedBox(height: 16),
                    _buildSearchBar(isDark, primaryColor, apiUrl, token),
                    const SizedBox(height: 10),
                    _buildQuickFilters(isDark),
                  ],
                ),
              ),
            ),

            // Contenido principal: Loading, Error o Listado
            if (_isLoading)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: SchoolTheme.electricCyan),
                ),
              )
            else if (_errorMessage != null)
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 54, color: SchoolTheme.danger),
                        const SizedBox(height: 12),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isDark ? SchoolTheme.textSecondary : Colors.black87,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _loadDashboardData,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SchoolTheme.electricBlue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (_filteredAlumnos.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.person_search_rounded,
                        size: 56,
                        color: isDark ? Colors.white24 : Colors.grey.withOpacity(0.4),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No se encontraron alumnos con los filtros seleccionados.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_searchQuery.isNotEmpty ||
                          _filterEstadoAcademico != 'todos' ||
                          _filterEstadoCuenta != 'todos')
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _searchController.clear();
                              _searchQuery = '';
                              _filterEstadoAcademico = 'todos';
                              _filterEstadoCuenta = 'todos';
                            });
                          },
                          icon: const Icon(Icons.clear_all_rounded, size: 18),
                          label: const Text('Limpiar Filtros'),
                        ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  4,
                  16,
                  SchoolTheme.safeBottomPadding(context, extra: 72),
                ),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final alumno = _filteredAlumnos[index];
                      return _buildStudentCard(alumno, isDark, apiUrl, token);
                    },
                    childCount: _filteredAlumnos.length,
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: SchoolTheme.safeBottomPadding(context, extra: 8)),
        child: FloatingActionButton.extended(
          backgroundColor: SchoolTheme.electricBlue,
          foregroundColor: Colors.white,
          elevation: 4,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Pre-registrar', style: TextStyle(fontWeight: FontWeight.bold)),
          onPressed: () => _showPreRegistroDialog(apiUrl, token),
        ),
      ),
    );
  }

  // Banner superior con título y badge de oficina/secretaría
  Widget _buildHeaderBanner(bool isDark, Color primaryColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            isDark ? SchoolTheme.surfaceElevated : Colors.white,
            isDark ? SchoolTheme.surfaceDark : Colors.blue.shade50,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: SchoolTheme.cardRadius,
        border: Border.all(
          color: isDark ? SchoolTheme.borderHighlight : Colors.blue.shade200,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: SchoolTheme.electricBlue.withOpacity(0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.assignment_ind_rounded, color: SchoolTheme.electricCyan, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Secretaría Escolar',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Administración de matrículas, estados académicos y credenciales',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Fila de tarjetas KPI
  Widget _buildMetricsGrid(bool isDark) {
    final total = _metricas['total_alumnos'] ?? _alumnos.length;
    final regulares = _metricas['regulares'] ?? 0;
    final libres = _metricas['libres'] ?? 0;
    final bloqueadas = _metricas['cuentas_bloqueadas'] ?? 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 420;
        final cardTotal = _buildMetricCard(
          title: 'Total',
          value: total.toString(),
          icon: Icons.groups_rounded,
          color: SchoolTheme.electricBlue,
          isDark: isDark,
        );
        final cardRegulares = _buildMetricCard(
          title: 'Regulares',
          value: regulares.toString(),
          icon: Icons.check_circle_outline_rounded,
          color: SchoolTheme.success,
          isDark: isDark,
        );
        final cardLibres = _buildMetricCard(
          title: 'Libres',
          value: libres.toString(),
          icon: Icons.warning_amber_rounded,
          color: SchoolTheme.warning,
          isDark: isDark,
        );
        final cardBloqueados = _buildMetricCard(
          title: 'Bloqueados',
          value: bloqueadas.toString(),
          icon: Icons.lock_outline_rounded,
          color: SchoolTheme.danger,
          isDark: isDark,
        );

        if (isNarrow) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: cardTotal),
                  const SizedBox(width: 8),
                  Expanded(child: cardRegulares),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: cardLibres),
                  const SizedBox(width: 8),
                  Expanded(child: cardBloqueados),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: cardTotal),
            const SizedBox(width: 8),
            Expanded(child: cardRegulares),
            const SizedBox(width: 8),
            Expanded(child: cardLibres),
            const SizedBox(width: 8),
            Expanded(child: cardBloqueados),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: isDark ? SchoolTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade200,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? SchoolTheme.textPrimary : Colors.black87,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // Barra de búsqueda con filtros
  Widget _buildSearchBar(bool isDark, Color primaryColor, String apiUrl, String token) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            decoration: SchoolTheme.inputDecoration(
              hintText: 'Buscar por Nombre, DNI o Legajo...',
              prefixIcon: Icons.search_rounded,
              isDark: isDark,
            ).copyWith(
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                        });
                      },
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            onChanged: (val) {
              setState(() {
                _searchQuery = val;
              });
            },
          ),
        ),
        const SizedBox(width: 8),
        // Botón Filtros
        Container(
          decoration: BoxDecoration(
            color: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade100,
            borderRadius: SchoolTheme.pillRadius,
            border: Border.all(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300),
          ),
          child: IconButton(
            icon: Icon(
              Icons.filter_list_rounded,
              color: (_filterEstadoAcademico != 'todos' || _filterEstadoCuenta != 'todos')
                  ? SchoolTheme.electricCyan
                  : (isDark ? Colors.white70 : Colors.grey.shade700),
            ),
            tooltip: 'Filtros avanzados',
            onPressed: () => _showFilterSheet(isDark),
          ),
        ),
      ],
    );
  }

  // Chips de filtro rápido
  Widget _buildQuickFilters(bool isDark) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildChip(label: 'Todos', isSelected: _filterEstadoAcademico == 'todos' && _filterEstadoCuenta == 'todos', onTap: () {
            setState(() {
              _filterEstadoAcademico = 'todos';
              _filterEstadoCuenta = 'todos';
            });
          }, isDark: isDark),
          const SizedBox(width: 6),
          _buildChip(label: 'Regulares', isSelected: _filterEstadoAcademico == 'regular', onTap: () {
            setState(() {
              _filterEstadoAcademico = _filterEstadoAcademico == 'regular' ? 'todos' : 'regular';
            });
          }, isDark: isDark, activeColor: SchoolTheme.success),
          const SizedBox(width: 6),
          _buildChip(label: 'Libres', isSelected: _filterEstadoAcademico == 'libre', onTap: () {
            setState(() {
              _filterEstadoAcademico = _filterEstadoAcademico == 'libre' ? 'todos' : 'libre';
            });
          }, isDark: isDark, activeColor: SchoolTheme.warning),
          const SizedBox(width: 6),
          _buildChip(label: 'Bloqueados', isSelected: _filterEstadoCuenta == 'bloqueada', onTap: () {
            setState(() {
              _filterEstadoCuenta = _filterEstadoCuenta == 'bloqueada' ? 'todos' : 'bloqueada';
            });
          }, isDark: isDark, activeColor: SchoolTheme.danger),
          const SizedBox(width: 6),
          _buildChip(label: 'Bajas', isSelected: _filterEstadoAcademico == 'baja', onTap: () {
            setState(() {
              _filterEstadoAcademico = _filterEstadoAcademico == 'baja' ? 'todos' : 'baja';
            });
          }, isDark: isDark, activeColor: Colors.grey),
        ],
      ),
    );
  }

  Widget _buildChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
    Color activeColor = SchoolTheme.electricBlue,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withOpacity(0.2)
              : (isDark ? SchoolTheme.surfaceDark : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? activeColor
                : (isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? activeColor : (isDark ? SchoolTheme.textSecondary : Colors.grey.shade700),
          ),
        ),
      ),
    );
  }

  // Tarjeta de Alumno
  Widget _buildStudentCard(dynamic item, bool isDark, String apiUrl, String token) {
    final rawNom = (item['nombre'] ?? item['name'] ?? '').toString().trim();
    final cleanNom = (rawNom == 'null' || rawNom == 'None') ? '' : rawNom;
    final rawApe = (item['apellido'] ?? '').toString().trim();
    final cleanApe = (rawApe == 'null' || rawApe == 'None') ? '' : rawApe;

    String fullName = '$cleanNom $cleanApe'.trim();
    if (fullName.isEmpty && item['user'] != null && item['user'] is Map) {
      final uName = (item['user']['name'] ?? item['user']['nombre'] ?? '').toString().trim();
      if (uName.isNotEmpty && uName != 'null') fullName = uName;
    }
    if (fullName.isEmpty) {
      final tempDni = (item['dni'] ?? '').toString().trim();
      fullName = (tempDni.isNotEmpty && tempDni != 'null') ? 'Alumno DNI $tempDni' : 'Alumno';
    }

    final dni = (item['dni'] ?? (item['user'] != null ? item['user']['dni'] : null) ?? 'S/D').toString();
    final curso = (item['curso'] ?? '').toString().replaceAll('null', '').trim();
    final division = (item['division'] ?? '').toString().replaceAll('null', '').trim();
    final turno = (item['turno'] ?? '').toString().replaceAll('null', '').trim();
    final legajo = (item['legajo'] ?? '').toString().replaceAll('null', '').trim();

    final estadoAcademico = (item['estado_academico'] ?? 'regular').toString().toLowerCase();
    final estadoCuenta = (item['estado_cuenta'] ?? 'activa').toString().toLowerCase();
    final estadoIdentidad = (item['estado_identidad'] ?? 'pendiente').toString().toLowerCase();

    final cursoLabel = curso.isNotEmpty ? '$curso $division'.trim() : 'S/C';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: SchoolTheme.cardDecoration(isDark: isDark),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: SchoolTheme.cardRadius,
          onTap: () => _showStudentDetailModal(item, apiUrl, token),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Avatar con iniciales
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: estadoCuenta == 'bloqueada'
                            ? SchoolTheme.danger.withOpacity(0.15)
                            : SchoolTheme.electricBlue.withOpacity(0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: estadoCuenta == 'bloqueada'
                              ? SchoolTheme.danger.withOpacity(0.4)
                              : SchoolTheme.electricBlue.withOpacity(0.4),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          _getInitials(fullName),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: estadoCuenta == 'bloqueada'
                                ? SchoolTheme.danger
                                : SchoolTheme.electricCyan,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Info principal
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fullName,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'DNI: $dni ${legajo.isNotEmpty ? '• Legajo: $legajo' : ''}',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                            ),
                          ),
                          if (curso.isNotEmpty || turno.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Curso: $cursoLabel ${turno.isNotEmpty ? '($turno)' : ''}',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Flecha detalle
                    Icon(
                      Icons.chevron_right_rounded,
                      color: isDark ? Colors.white38 : Colors.grey.shade400,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Badges de los 3 estados
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _buildStatusBadge(
                      label: estadoAcademico.toUpperCase(),
                      icon: Icons.school_rounded,
                      color: _getAcademicoColor(estadoAcademico),
                    ),
                    _buildStatusBadge(
                      label: estadoCuenta == 'bloqueada' ? 'CUENTA BLOQUEADA' : 'CUENTA ACTIVA',
                      icon: estadoCuenta == 'bloqueada' ? Icons.lock_rounded : Icons.check_circle_rounded,
                      color: estadoCuenta == 'bloqueada' ? SchoolTheme.danger : SchoolTheme.success,
                    ),
                    _buildStatusBadge(
                      label: estadoIdentidad == 'verificado' ? 'IDENTIDAD OK' : 'ID PENDIENTE',
                      icon: estadoIdentidad == 'verificado' ? Icons.verified_user_rounded : Icons.schedule_rounded,
                      color: estadoIdentidad == 'verificado' ? SchoolTheme.electricCyan : SchoolTheme.warning,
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

  Widget _buildStatusBadge({
    required String label,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Color _getAcademicoColor(String estado) {
    switch (estado) {
      case 'regular':
        return SchoolTheme.success;
      case 'libre':
        return SchoolTheme.warning;
      case 'egresado':
        return SchoolTheme.electricCyan;
      case 'baja':
        return SchoolTheme.danger;
      default:
        return Colors.blueGrey;
    }
  }

  String _getInitials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    } else if (parts.isNotEmpty && parts[0].isNotEmpty) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return 'AL';
  }

  // ---------------------------------------------------------------------------
  // MODAL FILTROS
  // ---------------------------------------------------------------------------
  void _showFilterSheet(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? SchoolTheme.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, SchoolTheme.safeBottomPadding(context, extra: 20)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Filtrar Alumnos',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  const Text('Estado Académico:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: ['todos', 'regular', 'libre', 'egresado', 'baja'].map((st) {
                      final sel = _filterEstadoAcademico == st;
                      return ChoiceChip(
                        label: Text(st.toUpperCase()),
                        selected: sel,
                        onSelected: (val) {
                          setModalState(() => _filterEstadoAcademico = st);
                          setState(() => _filterEstadoAcademico = st);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text('Estado de Cuenta:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: ['todos', 'activa', 'bloqueada'].map((cu) {
                      final sel = _filterEstadoCuenta == cu;
                      return ChoiceChip(
                        label: Text(cu.toUpperCase()),
                        selected: sel,
                        onSelected: (val) {
                          setModalState(() => _filterEstadoCuenta = cu);
                          setState(() => _filterEstadoCuenta = cu);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SchoolTheme.electricBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Aplicar Filtros'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // PRE-REGISTRAR ALUMNO (SECRETARÍA)
  // ---------------------------------------------------------------------------
  void _showPreRegistroDialog(String apiUrl, String token) {
    final formKey = GlobalKey<FormState>();
    final dniCtrl = TextEditingController();
    final nombreCtrl = TextEditingController();
    final apellidoCtrl = TextEditingController();
    final fechaNacCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final legajoCtrl = TextEditingController();
    final folioCtrl = TextEditingController();

    String selectedCurso = '1°';
    String selectedDivision = '1°';
    String selectedTurno = 'Mañana';
    String tempPasswordPreview = 'Ingrese DNI y fecha';

    void updatePasswordPreview() {
      final dni = dniCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
      final last4 = dni.length >= 4 ? dni.substring(dni.length - 4) : dni.padLeft(4, '0');
      final dateStr = fechaNacCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
      if (dni.isNotEmpty && dateStr.length >= 8) {
        tempPasswordPreview = '$dateStr$last4';
      } else {
        tempPasswordPreview = 'Fecha (DDMMAAAA) + últimos 4 DNI';
      }
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: isDark ? SchoolTheme.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(context).viewInsets.bottom + SchoolTheme.safeBottomPadding(context, extra: 20),
              ),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: SchoolTheme.electricBlue.withOpacity(0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.person_add_alt_1_rounded, color: SchoolTheme.electricCyan, size: 22),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Pre-registrar Alumno',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Crea la matrícula institucional. Se generará una clave temporal obligatoria para su primer ingreso.',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // DNI
                      TextFormField(
                        controller: dniCtrl,
                        keyboardType: TextInputType.number,
                        decoration: SchoolTheme.inputDecoration(
                          labelText: 'DNI del Alumno *',
                          hintText: 'Ej: 46123456',
                          prefixIcon: Icons.badge_outlined,
                          isDark: isDark,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                        onChanged: (_) {
                          setModalState(() => updatePasswordPreview());
                        },
                      ),
                      const SizedBox(height: 10),

                      // Nombre y Apellido
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: nombreCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Nombre *',
                                prefixIcon: Icons.person_outline,
                                isDark: isDark,
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: apellidoCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Apellido *',
                                prefixIcon: Icons.person_outline,
                                isDark: isDark,
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Fecha de Nacimiento (con DatePicker)
                      TextFormField(
                        controller: fechaNacCtrl,
                        readOnly: true,
                        decoration: SchoolTheme.inputDecoration(
                          labelText: 'Fecha de Nacimiento *',
                          hintText: 'DD/MM/AAAA',
                          prefixIcon: Icons.calendar_today_rounded,
                          isDark: isDark,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: DateTime(2008, 1, 1),
                            firstDate: DateTime(1990),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            final dd = picked.day.toString().padLeft(2, '0');
                            final mm = picked.month.toString().padLeft(2, '0');
                            final yyyy = picked.year.toString();
                            fechaNacCtrl.text = '$dd/$mm/$yyyy';
                            setModalState(() => updatePasswordPreview());
                          }
                        },
                      ),
                      const SizedBox(height: 10),

                      // Curso, División y Turno
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedCurso,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Curso',
                                isDark: isDark,
                              ),
                              items: ['1°', '2°', '3°', '4°', '5°', '6°', '7°'].map((c) {
                                return DropdownMenuItem(value: c, child: Text(c));
                              }).toList(),
                              onChanged: (v) => setModalState(() => selectedCurso = v ?? '1°'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedDivision,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'División',
                                isDark: isDark,
                              ),
                              items: ['1°', '2°', '3°', '4°', '5°', '6°', '7°', '8°', '9°', '10°'].map((d) {
                                return DropdownMenuItem(value: d, child: Text(d));
                              }).toList(),
                              onChanged: (v) => setModalState(() => selectedDivision = v ?? '1°'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedTurno,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Turno',
                                isDark: isDark,
                              ),
                              items: ['Mañana', 'Tarde', 'Vespertino', 'Doble'].map((t) {
                                return DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 12)));
                              }).toList(),
                              onChanged: (v) => setModalState(() => selectedTurno = v ?? 'Mañana'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Email institucional (opcional)
                      TextFormField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: SchoolTheme.inputDecoration(
                          labelText: 'Correo Institucional (Opcional)',
                          hintText: 'alumno.dni@colegio.edu.ar',
                          prefixIcon: Icons.alternate_email_rounded,
                          isDark: isDark,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Legajo y Folio (opcionales)
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: legajoCtrl,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'N° Legajo (Opcional)',
                                prefixIcon: Icons.folder_open_rounded,
                                isDark: isDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: folioCtrl,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Folio (Opcional)',
                                prefixIcon: Icons.menu_book_rounded,
                                isDark: isDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Caja visual con la contraseña temporal que se generará
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: SchoolTheme.electricBlue.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: SchoolTheme.electricCyan.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.key_rounded, color: SchoolTheme.electricCyan, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Clave temporal inicial:',
                                    style: TextStyle(fontSize: 11, color: SchoolTheme.electricCyan),
                                  ),
                                  Text(
                                    tempPasswordPreview,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Botón submit
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: SchoolTheme.electricBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                        ),
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;

                          // Parse fecha nacimiento a YYYY-MM-DD
                          String isoDate = fechaNacCtrl.text.trim();
                          if (isoDate.contains('/')) {
                            final parts = isoDate.split('/');
                            if (parts.length == 3) {
                              isoDate = '${parts[2]}-${parts[1].padLeft(2, '0')}-${parts[0].padLeft(2, '0')}';
                            }
                          }

                          final body = {
                            'dni': dniCtrl.text.trim(),
                            'nombre': nombreCtrl.text.trim(),
                            'apellido': apellidoCtrl.text.trim(),
                            'fecha_nacimiento': isoDate,
                            'curso': selectedCurso,
                            'division': selectedDivision,
                            'turno': selectedTurno,
                            'email': emailCtrl.text.trim().isNotEmpty ? emailCtrl.text.trim() : null,
                            'legajo': legajoCtrl.text.trim().isNotEmpty ? legajoCtrl.text.trim() : null,
                            'folio': folioCtrl.text.trim().isNotEmpty ? folioCtrl.text.trim() : null,
                          };

                          try {
                            Navigator.pop(context); // cerrar sheet
                            final res = await ApiClient.postSchoolData(apiUrl, '/secretaria/alumnos', body, token);
                            final pass = res['temp_password'] ?? tempPasswordPreview;
                            final emailFinal = res['email'] ?? emailCtrl.text.trim();

                            // Sincronizar en la tabla centralizada alumnos de Supabase
                            try {
                              final auth = Provider.of<AuthProvider>(context, listen: false);
                              await Supabase.instance.client.from('alumnos').upsert({
                                'escuela_id': auth.currentSchool?.id,
                                'nombre_completo': nombreCtrl.text.trim(),
                                'apellido': apellidoCtrl.text.trim(),
                                'dni': dniCtrl.text.trim(),
                                'correo_electronico': emailFinal,
                                'contrasena': pass.toString(),
                                'legajo': legajoCtrl.text.trim(),
                                'curso_division': '$selectedCurso $selectedDivision'.trim(),
                                'estado_academico': 'REGULAR',
                                'primer_ingreso': true,
                                'activo': true,
                              }, onConflict: 'correo_electronico');
                            } catch (se) {
                              debugPrint('Aviso: no se pudo sincronizar alumno en Supabase: $se');
                            }

                            if (mounted) {
                              _showCreatedCredentialsDialog(
                                nombre: '${nombreCtrl.text.trim()} ${apellidoCtrl.text.trim()}',
                                dni: dniCtrl.text.trim(),
                                email: emailFinal,
                                tempPassword: pass.toString(),
                              );
                              _loadDashboardData();
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error al pre-registrar alumno: $e'),
                                  backgroundColor: SchoolTheme.danger,
                                ),
                              );
                            }
                          }
                        },
                        child: const Text(
                          'Pre-registrar Alumno',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Dialog con credenciales creadas y botón de copiar
  void _showCreatedCredentialsDialog({
    required String nombre,
    required String dni,
    required String email,
    required String tempPassword,
  }) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: SchoolTheme.cardRadius),
          title: Row(
            children: const [
              Icon(Icons.check_circle_rounded, color: SchoolTheme.success),
              SizedBox(width: 8),
              Text('Alumno Registrado'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Se dio de alta al alumno $nombre con éxito.', style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('DNI / Usuario: $dni', style: const TextStyle(fontWeight: FontWeight.bold)),
                    if (email.isNotEmpty) Text('Email: $email'),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Text('Clave Temporal: ', style: TextStyle(fontWeight: FontWeight.bold)),
                        SelectableText(
                          tempPassword,
                          style: const TextStyle(
                            color: SchoolTheme.electricBlue,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Nota: El alumno deberá cambiar esta clave obligatoriamente en su primer inicio de sesión.',
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Copiar Credenciales'),
              onPressed: () {
                Clipboard.setData(ClipboardData(
                  text: 'Usuario: $dni\nClave temporal: $tempPassword\nAcceso a Mi Técnica',
                ));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Credenciales copiadas al portapapeles')),
                );
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: SchoolTheme.electricBlue, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Aceptar'),
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // FICHA DE GESTIÓN DE ALUMNO (SECRETARÍA & OFICINA DE ALUMNOS)
  // ---------------------------------------------------------------------------
  void _showStudentDetailModal(dynamic alumno, String apiUrl, String token) {
    final rawNom = (alumno['nombre'] ?? alumno['name'] ?? '').toString().trim();
    final cleanNom = (rawNom == 'null' || rawNom == 'None') ? '' : rawNom;
    final rawApe = (alumno['apellido'] ?? '').toString().trim();
    final cleanApe = (rawApe == 'null' || rawApe == 'None') ? '' : rawApe;

    String fullName = '$cleanNom $cleanApe'.trim();
    if (fullName.isEmpty && alumno['user'] != null && alumno['user'] is Map) {
      final uName = (alumno['user']['name'] ?? alumno['user']['nombre'] ?? '').toString().trim();
      if (uName.isNotEmpty && uName != 'null') fullName = uName;
    }
    if (fullName.isEmpty) fullName = 'Alumno';

    final dni = (alumno['dni'] ?? (alumno['user'] != null ? alumno['user']['dni'] : null) ?? 'S/D').toString();
    final alumnoId = alumno['id'] as int;

    String estadoAcademico = (alumno['estado_academico'] ?? 'regular').toString().toLowerCase();
    String estadoCuenta = (alumno['estado_cuenta'] ?? 'activa').toString().toLowerCase();
    String estadoIdentidad = (alumno['estado_identidad'] ?? 'pendiente').toString().toLowerCase();

    List<dynamic> files = [];
    bool loadingFiles = true;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: isDark ? SchoolTheme.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            if (loadingFiles) {
              ApiClient.getSchoolData(apiUrl, '/archivos/alumno/$alumnoId', token).then((data) {
                setModalState(() {
                  files = data;
                  loadingFiles = false;
                });
              }).catchError((_) {
                setModalState(() {
                  loadingFiles = false;
                });
              });
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                SchoolTheme.safeBottomPadding(context, extra: 24),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header con nombre y cerrar
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                fullName,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'DNI: $dni  •  ID Alumno: $alumnoId',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Badges de estado actual
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _buildStatusBadge(
                          label: estadoAcademico.toUpperCase(),
                          icon: Icons.school_rounded,
                          color: _getAcademicoColor(estadoAcademico),
                        ),
                        _buildStatusBadge(
                          label: estadoCuenta == 'bloqueada' ? 'BLOQUEADA' : 'ACTIVA',
                          icon: estadoCuenta == 'bloqueada' ? Icons.lock_rounded : Icons.check_circle_rounded,
                          color: estadoCuenta == 'bloqueada' ? SchoolTheme.danger : SchoolTheme.success,
                        ),
                        _buildStatusBadge(
                          label: estadoIdentidad == 'verificado' ? 'IDENTIDAD OK' : 'ID PENDIENTE',
                          icon: estadoIdentidad == 'verificado' ? Icons.verified_user_rounded : Icons.schedule_rounded,
                          color: estadoIdentidad == 'verificado' ? SchoolTheme.electricCyan : SchoolTheme.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(),

                    // SECCIÓN DE ACCIONES DE SEGURIDAD Y SECRETARÍA
                    const Text(
                      'Acciones de Secretaría',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),

                    // 1. Botón Reiniciar Contraseña
                    ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      tileColor: SchoolTheme.electricBlue.withOpacity(0.08),
                      leading: const Icon(Icons.lock_reset_rounded, color: SchoolTheme.electricCyan),
                      title: const Text('Reiniciar Contraseña Institucional', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      subtitle: const Text('Genera clave temporal institucional basada en fecha y DNI', style: TextStyle(fontSize: 11)),
                      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                      onTap: () => _handleResetPassword(alumnoId, fullName, dni, apiUrl, token),
                    ),
                    const SizedBox(height: 8),

                    // 2. Botón Bloquear / Desbloquear Cuenta
                    ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      tileColor: estadoCuenta == 'bloqueada'
                          ? SchoolTheme.success.withOpacity(0.08)
                          : SchoolTheme.danger.withOpacity(0.08),
                      leading: Icon(
                        estadoCuenta == 'bloqueada' ? Icons.lock_open_rounded : Icons.block_rounded,
                        color: estadoCuenta == 'bloqueada' ? SchoolTheme.success : SchoolTheme.danger,
                      ),
                      title: Text(
                        estadoCuenta == 'bloqueada' ? 'Desbloquear Cuenta' : 'Bloquear Cuenta',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: estadoCuenta == 'bloqueada' ? SchoolTheme.success : SchoolTheme.danger,
                        ),
                      ),
                      subtitle: Text(
                        estadoCuenta == 'bloqueada'
                            ? 'Permitir al alumno volver a iniciar sesión'
                            : 'Suspender acceso del alumno a la plataforma',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                      onTap: () => _handleToggleBloqueo(alumnoId, estadoCuenta == 'bloqueada', apiUrl, token, () {
                        setModalState(() {
                          estadoCuenta = (estadoCuenta == 'bloqueada') ? 'activa' : 'bloqueada';
                        });
                        _loadDashboardData();
                      }),
                    ),
                    const SizedBox(height: 8),

                    // 3. Botón Cambiar Estado Académico
                    ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      tileColor: SchoolTheme.warning.withOpacity(0.08),
                      leading: const Icon(Icons.swap_horiz_rounded, color: SchoolTheme.warning),
                      title: const Text('Cambiar Estado Académico', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      subtitle: Text('Estado actual: ${estadoAcademico.toUpperCase()}', style: const TextStyle(fontSize: 11)),
                      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                      onTap: () => _handleChangeEstadoAcademico(alumnoId, estadoAcademico, apiUrl, token, (newStatus) {
                        setModalState(() {
                          estadoAcademico = newStatus;
                        });
                        _loadDashboardData();
                      }),
                    ),
                    const SizedBox(height: 16),
                    const Divider(),

                    // SECCIÓN DE DOCUMENTOS DE LEGAJO
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Documentos de Legajo',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.upload_file_rounded, size: 16),
                          label: const Text('Subir Archivo'),
                          onPressed: () async {
                            await _pickAndUploadLegajo(alumnoId, apiUrl, token);
                            setModalState(() {
                              loadingFiles = true;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    if (loadingFiles)
                      const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
                    else if (files.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'No hay documentos ni certificados subidos aún.',
                          style: TextStyle(fontSize: 12, color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600),
                        ),
                      )
                    else
                      ...files.map((f) {
                        final fName = f['nombre_archivo'] ?? 'Archivo';
                        final fileId = f['id'];
                        final fileUrl = '$apiUrl/archivos/file/$fileId';
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.description_outlined, color: SchoolTheme.electricCyan),
                          title: Text(fName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_red_eye_rounded, size: 18),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => FilePreviewScreen(
                                        fileName: fName,
                                        fileUrl: fileUrl,
                                        token: token,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.download_rounded, size: 18),
                                onPressed: () async {
                                  final uri = Uri.parse(fileUrl);
                                  if (await canLaunchUrl(uri)) {
                                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                                  }
                                },
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _handleResetPassword(int alumnoId, String nombre, String dni, String apiUrl, String token) {
    final motivoCtrl = TextEditingController(text: 'Reinicio solicitado por alumno / secretaría');

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: SchoolTheme.cardRadius),
          title: const Text('Reiniciar Contraseña'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('¿Seguro que desea reiniciar la clave de $nombre?'),
              const SizedBox(height: 8),
              const Text(
                'Se generará una contraseña temporal basada en la fecha de nacimiento y DNI. El alumno deberá cambiarla al ingresar.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: motivoCtrl,
                decoration: const InputDecoration(labelText: 'Motivo del reinicio', border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: SchoolTheme.electricBlue, foregroundColor: Colors.white),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  final res = await ApiClient.postSchoolData(
                    apiUrl,
                    '/secretaria/alumnos/$alumnoId/reset-password',
                    {'motivo': motivoCtrl.text.trim()},
                    token,
                  );
                  final tempPass = res['plain_password'] ?? res['temp_password'] ?? 'Clave reestablecida';

                  // Sincronizar en la tabla centralizada alumnos de Supabase
                  if (dni.isNotEmpty) {
                    try {
                      await Supabase.instance.client.from('alumnos').update({
                        'contrasena': tempPass.toString(),
                        'primer_ingreso': true,
                      }).eq('dni', dni);
                    } catch (se) {
                      debugPrint('Aviso: no se pudo sincronizar reinicio en Supabase: $se');
                    }
                  }

                  if (mounted) {
                    showDialog(
                      context: context,
                      builder: (ctx2) {
                        return AlertDialog(
                          shape: RoundedRectangleBorder(borderRadius: SchoolTheme.cardRadius),
                          title: Row(
                            children: const [
                              Icon(Icons.check_circle_rounded, color: SchoolTheme.success),
                              SizedBox(width: 8),
                              Text('Clave Reiniciada'),
                            ],
                          ),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Nueva contraseña temporal para $nombre:'),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: SchoolTheme.electricBlue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: SelectableText(
                                  tempPass,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                    letterSpacing: 1.2,
                                    color: SchoolTheme.electricBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          actions: [
                            TextButton.icon(
                              icon: const Icon(Icons.copy_rounded, size: 16),
                              label: const Text('Copiar'),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: tempPass));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Contraseña copiada al portapapeles')),
                                );
                              },
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: SchoolTheme.electricBlue, foregroundColor: Colors.white),
                              onPressed: () => Navigator.pop(ctx2),
                              child: const Text('Aceptar'),
                            ),
                          ],
                        );
                      },
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error al reiniciar clave: $e'), backgroundColor: SchoolTheme.danger),
                    );
                  }
                }
              },
              child: const Text('Confirmar Reinicio'),
            ),
          ],
        );
      },
    );
  }

  // Acción: Toggle Bloqueo
  void _handleToggleBloqueo(int alumnoId, bool actualmenteBloqueado, String apiUrl, String token, VoidCallback onSuccess) {
    final motivoCtrl = TextEditingController(
      text: actualmenteBloqueado ? 'Desbloqueo autorizado por secretaría' : 'Bloqueo administrativo',
    );

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: SchoolTheme.cardRadius),
          title: Text(actualmenteBloqueado ? 'Desbloquear Cuenta' : 'Bloquear Cuenta'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                actualmenteBloqueado
                    ? '¿Desea desbloquear la cuenta del alumno y restaurar su acceso?'
                    : '¿Desea bloquear el acceso del alumno a la plataforma?',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: motivoCtrl,
                decoration: const InputDecoration(labelText: 'Motivo', border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: actualmenteBloqueado ? SchoolTheme.success : SchoolTheme.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await ApiClient.putSchoolData(
                    apiUrl,
                    '/secretaria/alumnos/$alumnoId/bloqueo',
                    {
                      'bloquear': !actualmenteBloqueado,
                      'motivo': motivoCtrl.text.trim(),
                    },
                    token,
                  );
                  onSuccess();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(actualmenteBloqueado ? 'Cuenta desbloqueada con éxito' : 'Cuenta bloqueada con éxito'),
                        backgroundColor: actualmenteBloqueado ? SchoolTheme.success : SchoolTheme.danger,
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e'), backgroundColor: SchoolTheme.danger),
                    );
                  }
                }
              },
              child: Text(actualmenteBloqueado ? 'Desbloquear' : 'Bloquear'),
            ),
          ],
        );
      },
    );
  }

  // Acción: Cambiar Estado Académico
  void _handleChangeEstadoAcademico(int alumnoId, String estadoActual, String apiUrl, String token, Function(String) onSuccess) {
    String nuevoEstado = estadoActual;
    final motivoCtrl = TextEditingController(text: 'Actualización académica');

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: SchoolTheme.cardRadius),
              title: const Text('Cambiar Estado Académico'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    value: nuevoEstado,
                    decoration: const InputDecoration(labelText: 'Nuevo Estado Académico', border: OutlineInputBorder()),
                    items: ['regular', 'libre', 'egresado', 'baja'].map((st) {
                      return DropdownMenuItem(value: st, child: Text(st.toUpperCase()));
                    }).toList(),
                    onChanged: (v) => setDialogState(() => nuevoEstado = v ?? estadoActual),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: motivoCtrl,
                    decoration: const InputDecoration(labelText: 'Motivo del cambio', border: OutlineInputBorder()),
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: SchoolTheme.electricBlue, foregroundColor: Colors.white),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    try {
                      await ApiClient.putSchoolData(
                        apiUrl,
                        '/secretaria/alumnos/$alumnoId/estado-academico',
                        {
                          'nuevo_estado': nuevoEstado,
                          'motivo': motivoCtrl.text.trim(),
                        },
                        token,
                      );
                      onSuccess(nuevoEstado);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Estado actualizado a ${nuevoEstado.toUpperCase()}')),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error al cambiar estado: $e'), backgroundColor: SchoolTheme.danger),
                        );
                      }
                    }
                  },
                  child: const Text('Guardar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Subir documento de legajo
  Future<void> _pickAndUploadLegajo(int alumnoId, String apiUrl, String token) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles();
      if (result != null && result.files.single.path != null) {
        String filePath = result.files.single.path!;
        String fileName = result.files.single.name;

        var uri = Uri.parse('$apiUrl/archivos/upload');
        var request = http.MultipartRequest('POST', uri);
        request.headers['Authorization'] = 'Bearer $token';
        request.headers['bypass-tunnel-reminder'] = 'true';
        request.fields['alumno_id'] = alumnoId.toString();
        request.files.add(await http.MultipartFile.fromPath('file', filePath, filename: fileName));

        var streamedResponse = await request.send();
        var response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode >= 200 && response.statusCode < 300) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Documento adjuntado al legajo con éxito')),
            );
          }
        } else {
          throw Exception('Código ${response.statusCode}');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al subir documento: $e'), backgroundColor: SchoolTheme.danger),
        );
      }
    }
  }
}
