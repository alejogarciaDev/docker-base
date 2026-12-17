import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../providers/auth_provider.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/school_theme.dart';
import '../drive/file_preview_screen.dart';

class OficinaAlumnosView extends StatefulWidget {
  const OficinaAlumnosView({super.key});

  @override
  State<OficinaAlumnosView> createState() => _OficinaAlumnosViewState();
}

class _OficinaAlumnosViewState extends State<OficinaAlumnosView> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  String? _errorMessage;

  List<dynamic> _alumnos = [];
  List<dynamic> _tramites = [];
  bool _isLoadingTramites = false;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  String _filterCategoria = 'todos'; // 'todos', 'regulares', 'ex_alumnos'
  String _filterCurso = 'todos';
  String _filterDivision = 'todas';
  String _filterTurno = 'todos';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 1 && _tramites.isEmpty) {
        _loadTramites();
      }
    });
    _loadDashboardData();
  }

  @override
  void dispose() {
    _tabController.dispose();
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

  Future<void> _loadTramites() async {
    setState(() => _isLoadingTramites = true);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    try {
      final list = await ApiClient.getSchoolData(apiUrl, '/oficina/tramites', token);
      if (mounted) {
        setState(() {
          _tramites = list;
          _isLoadingTramites = false;
        });
      }
    } catch (e) {
      debugPrint('Aviso: no se pudieron cargar trámites: $e');
      if (mounted) {
        setState(() => _isLoadingTramites = false);
      }
    }
  }

  List<dynamic> get _filteredAlumnos {
    return _alumnos.where((item) {
      final nombre = '${item['nombre'] ?? item['name'] ?? ''} ${item['apellido'] ?? ''}'.toLowerCase();
      final dni = (item['dni'] ?? '').toString().toLowerCase();
      final legajo = (item['legajo'] ?? '').toString().toLowerCase();
      final folio = (item['folio'] ?? '').toString().toLowerCase();
      final cursoItem = (item['curso'] ?? '').toString().toLowerCase();
      final divItem = (item['division'] ?? '').toString().toLowerCase();
      final turnoItem = (item['turno'] ?? '').toString().toLowerCase();
      final estadoAcad = (item['estado_academico'] ?? 'regular').toString().toLowerCase();

      final esExAlumno = estadoAcad == 'egresado' || estadoAcad == 'baja' || estadoAcad == 'inactivo';

      if (_filterCategoria == 'regulares' && esExAlumno) return false;
      if (_filterCategoria == 'ex_alumnos' && !esExAlumno) return false;

      final q = _searchQuery.toLowerCase().trim();
      final matchesQuery = q.isEmpty ||
          nombre.contains(q) ||
          dni.contains(q) ||
          legajo.contains(q) ||
          folio.contains(q) ||
          cursoItem.contains(q);

      final matchesCurso = _filterCurso == 'todos' || cursoItem.contains(_filterCurso.toLowerCase());
      final matchesDiv = _filterDivision == 'todas' || divItem.contains(_filterDivision.toLowerCase());
      final matchesTurno = _filterTurno == 'todos' || turnoItem.contains(_filterTurno.toLowerCase());

      return matchesQuery && matchesCurso && matchesDiv && matchesTurno;
    }).toList();
  }

  int get _countExAlumnos {
    return _alumnos.where((item) {
      final ac = (item['estado_academico'] ?? 'regular').toString().toLowerCase();
      return ac == 'egresado' || ac == 'baja' || ac == 'inactivo';
    }).length;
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
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderBanner(isDark, primaryColor, apiUrl, token),
                  const SizedBox(height: 12),
                  _buildTabBar(isDark),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            // TAB 1: Búsqueda, Legajos y Edición de Alumnos
            _buildAlumnosSearchTab(isDark, primaryColor, apiUrl, token),
            // TAB 2: Trámites y Certificados
            _buildTramitesTab(isDark, apiUrl, token),
          ],
        ),
      ),
      floatingActionButton: _tabController.index == 0
          ? Padding(
              padding: EdgeInsets.only(bottom: SchoolTheme.safeBottomPadding(context, extra: 8)),
              child: FloatingActionButton.extended(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
                elevation: 4,
                icon: const Icon(Icons.history_edu_rounded),
                label: const Text('Registrar Ex Alumno', style: TextStyle(fontWeight: FontWeight.bold)),
                onPressed: () => _showRegisterExAlumnoDialog(apiUrl, token),
              ),
            )
          : null,
    );
  }

  // ---------------------------------------------------------------------------
  // HEADER BANNER
  // ---------------------------------------------------------------------------
  Widget _buildHeaderBanner(bool isDark, Color primaryColor, String apiUrl, String token) {
    final total = _alumnos.length;
    final totalExAlumnos = _countExAlumnos;
    final totalRegulares = total - totalExAlumnos;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: SchoolTheme.electricBlue.withOpacity(0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.badge_rounded, color: SchoolTheme.electricCyan, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Oficina de Alumnos',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Búsqueda, legajos escolares y archivo de ex alumnos',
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
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildHeaderStatBadge(
                label: 'Regulares',
                count: totalRegulares,
                color: SchoolTheme.success,
                isDark: isDark,
              ),
              const SizedBox(width: 8),
              _buildHeaderStatBadge(
                label: 'Ex Alumnos',
                count: totalExAlumnos,
                color: const Color(0xFFA855F7), // Purple / Egresados
                isDark: isDark,
              ),
              const Spacer(),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 1,
                ),
                icon: const Icon(Icons.history_edu_rounded, size: 16),
                label: const Text('Ex Alumno', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                onPressed: () => _showRegisterExAlumnoDialog(apiUrl, token),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderStatBadge({
    required String label,
    required int count,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 6),
          Text(
            '$count $label',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB BAR
  // ---------------------------------------------------------------------------
  Widget _buildTabBar(bool isDark) {
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: isDark ? SchoolTheme.surfaceDark : Colors.grey.shade200,
        borderRadius: BorderRadius.circular(12),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: SchoolTheme.electricBlue,
        ),
        labelColor: Colors.white,
        unselectedLabelColor: isDark ? SchoolTheme.textSecondary : Colors.grey.shade700,
        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        tabs: const [
          Tab(
            iconMargin: EdgeInsets.zero,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_rounded, size: 16),
                SizedBox(width: 6),
                Text('Alumnos y Legajos'),
              ],
            ),
          ),
          Tab(
            iconMargin: EdgeInsets.zero,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.assignment_turned_in_rounded, size: 16),
                SizedBox(width: 6),
                Text('Trámites'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 1: BÚSQUEDA Y EDICIÓN DE ALUMNOS (INCLUYE REGISTRO DE EX ALUMNOS)
  // ---------------------------------------------------------------------------
  Widget _buildAlumnosSearchTab(bool isDark, Color primaryColor, String apiUrl, String token) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: SchoolTheme.electricCyan));
    }

    if (_errorMessage != null) {
      return Center(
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
      );
    }

    final filtered = _filteredAlumnos;

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      color: SchoolTheme.electricCyan,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // Barra de búsqueda prominente y filtros de categoría
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSearchBar(isDark),
                  const SizedBox(height: 8),
                  _buildCategoryFilterRow(isDark),
                  const SizedBox(height: 8),
                  _buildFilterBar(isDark),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Mostrando ${filtered.length} de ${_alumnos.length} registros',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (_searchQuery.isNotEmpty || _filterCategoria != 'todos' || _filterCurso != 'todos' || _filterDivision != 'todas' || _filterTurno != 'todos')
                        InkWell(
                          onTap: () {
                            setState(() {
                              _searchController.clear();
                              _searchQuery = '';
                              _filterCategoria = 'todos';
                              _filterCurso = 'todos';
                              _filterDivision = 'todas';
                              _filterTurno = 'todos';
                            });
                          },
                          child: const Text(
                            'Limpiar filtros',
                            style: TextStyle(
                              fontSize: 12,
                              color: SchoolTheme.electricCyan,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Listado de alumnos
          if (filtered.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _filterCategoria == 'ex_alumnos' ? Icons.history_edu_rounded : Icons.person_search_rounded,
                      size: 56,
                      color: isDark ? Colors.white24 : Colors.grey.withOpacity(0.4),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _filterCategoria == 'ex_alumnos'
                          ? 'No hay ex alumnos registrados con estos criterios.'
                          : 'No se encontraron alumnos con los criterios de búsqueda.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                        fontSize: 14,
                      ),
                    ),
                    if (_filterCategoria == 'ex_alumnos') ...[
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Registrar Primer Ex Alumno'),
                        onPressed: () => _showRegisterExAlumnoDialog(apiUrl, token),
                      ),
                    ],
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
                    final alumno = filtered[index];
                    return _buildOficinaStudentCard(alumno, isDark, apiUrl, token);
                  },
                  childCount: filtered.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Barra de búsqueda con ícono y botón de limpiar
  Widget _buildSearchBar(bool isDark) {
    return TextField(
      controller: _searchController,
      decoration: SchoolTheme.inputDecoration(
        hintText: 'Buscar por Nombre, DNI, Legajo o Folio...',
        prefixIcon: Icons.search_rounded,
        isDark: isDark,
      ).copyWith(
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear_rounded, size: 18),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              )
            : null,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onChanged: (val) {
        setState(() => _searchQuery = val);
      },
    );
  }

  // Fila con filtros rápidos: Todos / Cursando / Ex Alumnos
  Widget _buildCategoryFilterRow(bool isDark) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildCategoryChip(
            label: 'Todos',
            icon: Icons.groups_rounded,
            isSelected: _filterCategoria == 'todos',
            color: SchoolTheme.electricBlue,
            isDark: isDark,
            onTap: () => setState(() => _filterCategoria = 'todos'),
          ),
          const SizedBox(width: 8),
          _buildCategoryChip(
            label: 'Alumnos Cursando',
            icon: Icons.person_rounded,
            isSelected: _filterCategoria == 'regulares',
            color: SchoolTheme.success,
            isDark: isDark,
            onTap: () => setState(() => _filterCategoria = 'regulares'),
          ),
          const SizedBox(width: 8),
          _buildCategoryChip(
            label: '🎓 Ex Alumnos / Egresados',
            icon: Icons.school_rounded,
            isSelected: _filterCategoria == 'ex_alumnos',
            color: const Color(0xFFA855F7),
            isDark: isDark,
            onTap: () => setState(() => _filterCategoria = 'ex_alumnos'),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip({
    required String label,
    required IconData icon,
    required bool isSelected,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withOpacity(0.2)
              : (isDark ? SchoolTheme.surfaceDark : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? color : (isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isSelected ? color : (isDark ? Colors.white54 : Colors.grey.shade600)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? color : (isDark ? SchoolTheme.textSecondary : Colors.grey.shade700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Barra horizontal con filtros rápidos de Curso, División y Turno
  Widget _buildFilterBar(bool isDark) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          // Filtro de Año/Curso
          _buildFilterChipDropdown(
            label: _filterCurso == 'todos' ? 'Año / Curso' : 'Curso: $_filterCurso',
            isActive: _filterCurso != 'todos',
            isDark: isDark,
            items: ['todos', '1°', '2°', '3°', '4°', '5°', '6°', '7°'],
            onSelected: (val) => setState(() => _filterCurso = val),
          ),
          const SizedBox(width: 8),

          // Filtro de División
          _buildFilterChipDropdown(
            label: _filterDivision == 'todas' ? 'División' : 'Div: $_filterDivision',
            isActive: _filterDivision != 'todas',
            isDark: isDark,
            items: ['todas', '1°', '2°', '3°', '4°', '5°', '6°', '7°', '8°'],
            onSelected: (val) => setState(() => _filterDivision = val),
          ),
          const SizedBox(width: 8),

          // Filtro de Turno
          _buildFilterChipDropdown(
            label: _filterTurno == 'todos' ? 'Turno' : 'Turno: $_filterTurno',
            isActive: _filterTurno != 'todos',
            isDark: isDark,
            items: ['todos', 'Mañana', 'Tarde', 'Vespertino'],
            onSelected: (val) => setState(() => _filterTurno = val),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChipDropdown({
    required String label,
    required bool isActive,
    required bool isDark,
    required List<String> items,
    required ValueChanged<String> onSelected,
  }) {
    return PopupMenuButton<String>(
      tooltip: 'Filtrar',
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: isDark ? SchoolTheme.surfaceElevated : Colors.white,
      onSelected: onSelected,
      itemBuilder: (ctx) {
        return items.map((item) {
          final isCurrent = (item == 'todos' || item == 'todas')
              ? !isActive
              : label.contains(item);
          return PopupMenuItem<String>(
            value: item,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  item == 'todos' || item == 'todas' ? 'Todos' : item,
                  style: TextStyle(
                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                    color: isCurrent ? SchoolTheme.electricCyan : (isDark ? Colors.white : Colors.black87),
                  ),
                ),
                if (isCurrent)
                  const Icon(Icons.check_rounded, size: 16, color: SchoolTheme.electricCyan),
              ],
            ),
          );
        }).toList();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isActive
              ? SchoolTheme.electricBlue.withOpacity(0.2)
              : (isDark ? SchoolTheme.surfaceDark : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isActive
                ? SchoolTheme.electricCyan
                : (isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                color: isActive ? SchoolTheme.electricCyan : (isDark ? SchoolTheme.textSecondary : Colors.grey.shade700),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: 16,
              color: isActive ? SchoolTheme.electricCyan : (isDark ? Colors.white54 : Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // MODAL PARA REGISTRAR EX ALUMNOS / ALUMNOS HISTÓRICOS (OFICINA DE ALUMNOS)
  // ---------------------------------------------------------------------------
  void _showRegisterExAlumnoDialog(String apiUrl, String token) {
    final formKey = GlobalKey<FormState>();
    final dniCtrl = TextEditingController();
    final nombreCtrl = TextEditingController();
    final apellidoCtrl = TextEditingController();
    final fechaNacCtrl = TextEditingController();
    final anioEgresoCtrl = TextEditingController(text: DateTime.now().year.toString());
    final especialidadCtrl = TextEditingController();
    final legajoCtrl = TextEditingController();
    final folioCtrl = TextEditingController();
    final telefonoCtrl = TextEditingController();
    final observacionesCtrl = TextEditingController();

    String selectedCondicion = 'EGRESADO'; // 'EGRESADO' o 'BAJA'
    String selectedCurso = '7°';
    String selectedDivision = '1°';
    String selectedTurno = 'Mañana';

    final isDark = Theme.of(context).brightness == Brightness.dark;
    bool isSaving = false;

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
                16,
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
                      // Encabezado
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFA855F7).withOpacity(0.18),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.history_edu_rounded, color: Color(0xFFA855F7), size: 24),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Registrar Ex Alumno',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                                    ),
                                  ),
                                  Text(
                                    'Archivo escolar de egresados y ex alumnos',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                      const Divider(height: 18),

                      // Selector de Condición (Egresado vs Salió/Baja)
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Condición Académica Histórica:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: ChoiceChip(
                                    label: const Text('🎓 Egresado / Finalizó'),
                                    selected: selectedCondicion == 'EGRESADO',
                                    selectedColor: const Color(0xFFA855F7).withOpacity(0.25),
                                    onSelected: (val) {
                                      if (val) setModalState(() => selectedCondicion = 'EGRESADO');
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ChoiceChip(
                                    label: const Text('🚪 Dejó de Cursar / Baja'),
                                    selected: selectedCondicion == 'BAJA',
                                    selectedColor: Colors.orange.withOpacity(0.25),
                                    onSelected: (val) {
                                      if (val) setModalState(() => selectedCondicion = 'BAJA');
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // DNI
                      TextFormField(
                        controller: dniCtrl,
                        keyboardType: TextInputType.number,
                        decoration: SchoolTheme.inputDecoration(
                          labelText: 'DNI del Ex Alumno *',
                          hintText: 'Ej: 42123456',
                          prefixIcon: Icons.badge_outlined,
                          isDark: isDark,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'DNI requerido' : null,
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

                      // Año de egreso y Especialidad
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: anioEgresoCtrl,
                              keyboardType: TextInputType.number,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: selectedCondicion == 'EGRESADO' ? 'Año de Egreso' : 'Año de Salida',
                                prefixIcon: Icons.calendar_today_rounded,
                                isDark: isDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: especialidadCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Especialidad / Título',
                                hintText: 'Ej: Electromecánica',
                                prefixIcon: Icons.school_outlined,
                                isDark: isDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Último Curso, División y Turno
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedCurso,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Último Curso',
                                isDark: isDark,
                              ),
                              items: ['7°', '6°', '5°', '4°', '3°', '2°', '1°'].map((c) {
                                return DropdownMenuItem(value: c, child: Text(c));
                              }).toList(),
                              onChanged: (v) => setModalState(() => selectedCurso = v ?? '7°'),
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

                      // Legajo, Folio y Teléfono
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: legajoCtrl,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'N° Legajo',
                                prefixIcon: Icons.folder_open_rounded,
                                isDark: isDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TextFormField(
                              controller: folioCtrl,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Folio / Libro',
                                prefixIcon: Icons.menu_book_rounded,
                                isDark: isDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TextFormField(
                              controller: telefonoCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Contacto',
                                prefixIcon: Icons.phone_rounded,
                                isDark: isDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Observaciones / Libro Matriz
                      TextFormField(
                        controller: observacionesCtrl,
                        decoration: SchoolTheme.inputDecoration(
                          labelText: 'Observaciones / Libro Matriz',
                          hintText: 'Ej: Título retirado el 10/12/2023. Folio 45 Libro 3.',
                          prefixIcon: Icons.notes_rounded,
                          isDark: isDark,
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 18),

                      // Botón Guardar Ex Alumno
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                        ),
                        onPressed: isSaving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                setModalState(() => isSaving = true);

                                final dniVal = dniCtrl.text.trim();
                                final nomVal = nombreCtrl.text.trim();
                                final apeVal = apellidoCtrl.text.trim();

                                final body = {
                                  'dni': dniVal,
                                  'nombre': nomVal,
                                  'apellido': apeVal,
                                  'fecha_nacimiento': '2000-01-01',
                                  'curso': selectedCurso,
                                  'division': selectedDivision,
                                  'turno': selectedTurno,
                                  'estado_academico': selectedCondicion, // EGRESADO o BAJA
                                  'legajo': legajoCtrl.text.trim().isNotEmpty ? legajoCtrl.text.trim() : null,
                                  'folio': folioCtrl.text.trim().isNotEmpty ? folioCtrl.text.trim() : null,
                                  'telefono': telefonoCtrl.text.trim().isNotEmpty ? telefonoCtrl.text.trim() : null,
                                  'grupo_taller': especialidadCtrl.text.trim().isNotEmpty ? especialidadCtrl.text.trim() : null,
                                };

                                try {
                                  Map<String, dynamic> res = {};
                                  try {
                                    res = await ApiClient.postSchoolData(apiUrl, '/secretaria/alumnos', body, token);
                                  } catch (e1) {
                                    debugPrint('Fallback a /alumnos/ tras error: $e1');
                                    res = await ApiClient.postSchoolData(apiUrl, '/alumnos/', body, token);
                                  }

                                  final newId = res['id'] ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);

                                  // Actualizar en lista local
                                  final newAlumnoItem = {
                                    'id': newId,
                                    'dni': dniVal,
                                    'nombre': nomVal,
                                    'apellido': apeVal,
                                    'curso': selectedCurso,
                                    'division': selectedDivision,
                                    'turno': selectedTurno,
                                    'estado_academico': selectedCondicion.toLowerCase(),
                                    'estado_cuenta': 'inactiva',
                                    'legajo': legajoCtrl.text.trim(),
                                    'folio': folioCtrl.text.trim(),
                                    'telefono': telefonoCtrl.text.trim(),
                                    'grupo_taller': especialidadCtrl.text.trim(),
                                  };

                                  if (mounted) {
                                    setState(() {
                                      _alumnos.insert(0, newAlumnoItem);
                                    });

                                    Navigator.pop(context); // cerrar sheet de creación

                                    // Notificar al usuario y permitirle cargar legajos de inmediato
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Ex Alumno $nomVal $apeVal registrado en el archivo histórico.'),
                                        backgroundColor: SchoolTheme.success,
                                        action: SnackBarAction(
                                          label: 'Cargar Legajo',
                                          textColor: Colors.white,
                                          onPressed: () {
                                            _showStudentDetailModal(newAlumnoItem, apiUrl, token);
                                          },
                                        ),
                                      ),
                                    );
                                  }
                                } catch (err) {
                                  setModalState(() => isSaving = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Error al registrar ex alumno: $err'),
                                        backgroundColor: SchoolTheme.danger,
                                      ),
                                    );
                                  }
                                }
                              },
                        child: isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Text(
                                'Registrar en Archivo Histórico',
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

  // ---------------------------------------------------------------------------
  // TARJETA DE ALUMNO (OFICINA DE ALUMNOS)
  // Con botones de "Ver Información", "Cargar Legajo" y "Modificar"
  // ---------------------------------------------------------------------------
  Widget _buildOficinaStudentCard(dynamic item, bool isDark, String apiUrl, String token) {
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
    final folio = (item['folio'] ?? '').toString().replaceAll('null', '').trim();
    final telefono = (item['telefono'] ?? '').toString().replaceAll('null', '').trim();
    final grupoTaller = (item['grupo_taller'] ?? '').toString().replaceAll('null', '').trim();

    final estadoAcademico = (item['estado_academico'] ?? 'regular').toString().toLowerCase();
    final esExAlumno = estadoAcademico == 'egresado' || estadoAcademico == 'baja' || estadoAcademico == 'inactivo';

    final cursoLabel = curso.isNotEmpty ? '$curso $division'.trim() : 'S/C';

    Color cardBorderColor;
    if (estadoAcademico == 'egresado') {
      cardBorderColor = const Color(0xFFA855F7);
    } else if (estadoAcademico == 'baja') {
      cardBorderColor = Colors.orange;
    } else {
      cardBorderColor = isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? SchoolTheme.surfaceDark : Colors.white,
        borderRadius: SchoolTheme.cardRadius,
        border: Border.all(
          color: cardBorderColor.withOpacity(esExAlumno ? 0.6 : 0.4),
          width: esExAlumno ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera: Avatar + Datos principales
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar con iniciales
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: esExAlumno
                        ? const Color(0xFFA855F7).withOpacity(0.18)
                        : SchoolTheme.electricBlue.withOpacity(0.15),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: esExAlumno
                          ? const Color(0xFFA855F7).withOpacity(0.5)
                          : SchoolTheme.electricBlue.withOpacity(0.35),
                      width: 1.5,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      _getInitials(fullName),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: esExAlumno ? const Color(0xFFA855F7) : SchoolTheme.electricCyan,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              fullName,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                              ),
                            ),
                          ),
                          if (esExAlumno)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: (estadoAcademico == 'egresado' ? const Color(0xFFA855F7) : Colors.orange).withOpacity(0.18),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: estadoAcademico == 'egresado' ? const Color(0xFFA855F7) : Colors.orange,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    estadoAcademico == 'egresado' ? Icons.school_rounded : Icons.person_off_rounded,
                                    size: 11,
                                    color: estadoAcademico == 'egresado' ? const Color(0xFFA855F7) : Colors.orange,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    estadoAcademico == 'egresado' ? 'EX ALUMNO' : 'BAJA',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: estadoAcademico == 'egresado' ? const Color(0xFFA855F7) : Colors.orange,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'DNI: $dni ${legajo.isNotEmpty ? '• Legajo: $legajo' : ''}',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Badges de Curso / Turno y Estado Académico
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: SchoolTheme.electricBlue.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '$cursoLabel ${turno.isNotEmpty ? '($turno)' : ''}'.trim(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: SchoolTheme.electricCyan,
                              ),
                            ),
                          ),
                          if (grupoTaller.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.indigo.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                grupoTaller,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.indigoAccent,
                                ),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: _getAcademicoColor(estadoAcademico).withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              estadoAcademico.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: _getAcademicoColor(estadoAcademico),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (telefono.isNotEmpty || folio.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (telefono.isNotEmpty) ...[
                    Icon(Icons.phone_rounded, size: 13, color: isDark ? Colors.white38 : Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      telefono,
                      style: TextStyle(fontSize: 11, color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600),
                    ),
                    const SizedBox(width: 12),
                  ],
                  if (folio.isNotEmpty) ...[
                    Icon(Icons.menu_book_rounded, size: 13, color: isDark ? Colors.white38 : Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      'Folio: $folio',
                      style: TextStyle(fontSize: 11, color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600),
                    ),
                  ],
                ],
              ),
            ],

            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),

            // BOTONES DE ACCIÓN: Ver Información, Cargar Legajo y Modificar
            Row(
              children: [
                // Botón Ver Ficha y Legajo
                Expanded(
                  flex: 3,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? SchoolTheme.textPrimary : Colors.black87,
                      side: BorderSide(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    icon: const Icon(Icons.folder_shared_rounded, size: 16),
                    label: const Text('Ver Ficha y Legajo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    onPressed: () => _showStudentDetailModal(item, apiUrl, token),
                  ),
                ),
                const SizedBox(width: 8),
                // Botón Cargar Legajo Rápido
                Container(
                  decoration: BoxDecoration(
                    color: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300),
                  ),
                  child: IconButton(
                    tooltip: 'Subir archivo al legajo',
                    icon: const Icon(Icons.upload_file_rounded, size: 18, color: SchoolTheme.electricCyan),
                    onPressed: () => _pickAndUploadLegajo(item['id'] as int, apiUrl, token),
                  ),
                ),
                const SizedBox(width: 8),
                // Botón Modificar Información
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SchoolTheme.electricBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.edit_rounded, size: 15),
                    label: const Text('Modificar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    onPressed: () => _showEditStudentModal(item, apiUrl, token),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // MODAL PARA MODIFICAR INFORMACIÓN DEL ALUMNO (OFICINA DE ALUMNOS)
  // ---------------------------------------------------------------------------
  void _showEditStudentModal(dynamic alumno, String apiUrl, String token) {
    final formKey = GlobalKey<FormState>();
    final alumnoId = alumno['id'] as int;

    final rawNom = (alumno['nombre'] ?? alumno['name'] ?? '').toString().trim();
    final cleanNom = (rawNom == 'null' || rawNom == 'None') ? '' : rawNom;
    final rawApe = (alumno['apellido'] ?? '').toString().trim();
    final cleanApe = (rawApe == 'null' || rawApe == 'None') ? '' : rawApe;

    final nombreCtrl = TextEditingController(text: cleanNom);
    final apellidoCtrl = TextEditingController(text: cleanApe);
    final dniCtrl = TextEditingController(text: (alumno['dni'] ?? '').toString().replaceAll('null', ''));
    final telefonoCtrl = TextEditingController(text: (alumno['telefono'] ?? '').toString().replaceAll('null', ''));
    final legajoCtrl = TextEditingController(text: (alumno['legajo'] ?? '').toString().replaceAll('null', ''));
    final folioCtrl = TextEditingController(text: (alumno['folio'] ?? '').toString().replaceAll('null', ''));

    // Formato de fecha
    String initialDate = (alumno['fecha_nacimiento'] ?? '').toString().replaceAll('null', '');
    if (initialDate.contains('-')) {
      final parts = initialDate.split('-');
      if (parts.length == 3) {
        initialDate = '${parts[2]}/${parts[1]}/${parts[0]}';
      }
    }
    final fechaNacCtrl = TextEditingController(text: initialDate);

    String selectedCurso = (alumno['curso'] ?? '1°').toString().replaceAll('null', '').trim();
    if (selectedCurso.isEmpty || !['1°', '2°', '3°', '4°', '5°', '6°', '7°'].contains(selectedCurso)) {
      selectedCurso = '1°';
    }

    String selectedDivision = (alumno['division'] ?? '1°').toString().replaceAll('null', '').trim();
    if (selectedDivision.isEmpty || !['1°', '2°', '3°', '4°', '5°', '6°', '7°', '8°', '9°', '10°'].contains(selectedDivision)) {
      selectedDivision = '1°';
    }

    String selectedTurno = (alumno['turno'] ?? 'Mañana').toString().replaceAll('null', '').trim();
    if (selectedTurno.isEmpty || !['Mañana', 'Tarde', 'Vespertino', 'Doble'].contains(selectedTurno)) {
      selectedTurno = 'Mañana';
    }

    String selectedGrupoTaller = (alumno['grupo_taller'] ?? '').toString().replaceAll('null', '').trim();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    bool isSaving = false;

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
                16,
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
                      // Encabezado
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: SchoolTheme.electricBlue.withOpacity(0.18),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.edit_rounded, color: SchoolTheme.electricCyan, size: 22),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Modificar Alumno',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                                    ),
                                  ),
                                  Text(
                                    'ID: $alumnoId  •  DNI: ${dniCtrl.text}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                      const Divider(height: 20),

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

                      // Fecha de Nacimiento y Teléfono
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: fechaNacCtrl,
                              readOnly: true,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Fecha Nacimiento',
                                hintText: 'DD/MM/AAAA',
                                prefixIcon: Icons.calendar_today_rounded,
                                isDark: isDark,
                              ),
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: DateTime(2008, 1, 1),
                                  firstDate: DateTime(1980),
                                  lastDate: DateTime.now(),
                                );
                                if (picked != null) {
                                  final dd = picked.day.toString().padLeft(2, '0');
                                  final mm = picked.month.toString().padLeft(2, '0');
                                  final yyyy = picked.year.toString();
                                  setModalState(() {
                                    fechaNacCtrl.text = '$dd/$mm/$yyyy';
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: telefonoCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Teléfono',
                                prefixIcon: Icons.phone_rounded,
                                isDark: isDark,
                              ),
                            ),
                          ),
                        ],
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

                      // Legajo, Folio y Especialidad / Grupo
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: legajoCtrl,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'N° Legajo',
                                prefixIcon: Icons.folder_open_rounded,
                                isDark: isDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TextFormField(
                              controller: folioCtrl,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Folio',
                                prefixIcon: Icons.menu_book_rounded,
                                isDark: isDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TextFormField(
                              initialValue: selectedGrupoTaller,
                              decoration: SchoolTheme.inputDecoration(
                                labelText: 'Especialidad / Taller',
                                isDark: isDark,
                              ),
                              onChanged: (v) => selectedGrupoTaller = v.trim(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Botón Guardar Cambios
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: SchoolTheme.electricBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                        ),
                        onPressed: isSaving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                setModalState(() => isSaving = true);

                                // Convertir fecha a YYYY-MM-DD
                                String? isoDate;
                                final rawDate = fechaNacCtrl.text.trim();
                                if (rawDate.isNotEmpty) {
                                  if (rawDate.contains('/')) {
                                    final parts = rawDate.split('/');
                                    if (parts.length == 3) {
                                      isoDate = '${parts[2]}-${parts[1].padLeft(2, '0')}-${parts[0].padLeft(2, '0')}';
                                    }
                                  } else {
                                    isoDate = rawDate;
                                  }
                                }

                                final payload = {
                                  'nombre': nombreCtrl.text.trim(),
                                  'apellido': apellidoCtrl.text.trim(),
                                  'fecha_nacimiento': isoDate,
                                  'curso': selectedCurso,
                                  'division': selectedDivision,
                                  'turno': selectedTurno,
                                  'telefono': telefonoCtrl.text.trim().isNotEmpty ? telefonoCtrl.text.trim() : null,
                                  'legajo': legajoCtrl.text.trim().isNotEmpty ? legajoCtrl.text.trim() : null,
                                  'folio': folioCtrl.text.trim().isNotEmpty ? folioCtrl.text.trim() : null,
                                  'grupo_taller': selectedGrupoTaller.isNotEmpty ? selectedGrupoTaller : null,
                                };

                                try {
                                  try {
                                    await ApiClient.putSchoolData(apiUrl, '/secretaria/alumnos/$alumnoId', payload, token);
                                  } catch (e1) {
                                    debugPrint('Fallback a /alumnos/$alumnoId tras error: $e1');
                                    await ApiClient.putSchoolData(apiUrl, '/alumnos/$alumnoId', payload, token);
                                  }

                                  if (mounted) {
                                    setState(() {
                                      final idx = _alumnos.indexWhere((a) => a['id'] == alumnoId);
                                      if (idx != -1) {
                                        _alumnos[idx]['nombre'] = nombreCtrl.text.trim();
                                        _alumnos[idx]['apellido'] = apellidoCtrl.text.trim();
                                        _alumnos[idx]['curso'] = selectedCurso;
                                        _alumnos[idx]['division'] = selectedDivision;
                                        _alumnos[idx]['turno'] = selectedTurno;
                                        _alumnos[idx]['telefono'] = telefonoCtrl.text.trim();
                                        _alumnos[idx]['legajo'] = legajoCtrl.text.trim();
                                        _alumnos[idx]['folio'] = folioCtrl.text.trim();
                                        _alumnos[idx]['grupo_taller'] = selectedGrupoTaller;
                                        if (isoDate != null) _alumnos[idx]['fecha_nacimiento'] = isoDate;
                                      }
                                    });

                                    Navigator.pop(context);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Información de ${nombreCtrl.text.trim()} ${apellidoCtrl.text.trim()} actualizada correctamente.'),
                                        backgroundColor: SchoolTheme.success,
                                      ),
                                    );
                                  }
                                } catch (err) {
                                  setModalState(() => isSaving = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Error al modificar alumno: $err'),
                                        backgroundColor: SchoolTheme.danger,
                                      ),
                                    );
                                  }
                                }
                              },
                        child: isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Text(
                                'Guardar Cambios',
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

  // ---------------------------------------------------------------------------
  // FICHA COMPLETA DEL ALUMNO (VER INFORMACIÓN Y DOCUMENTOS DE LEGAJO)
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

    final curso = (alumno['curso'] ?? 'S/C').toString().replaceAll('null', '').trim();
    final division = (alumno['division'] ?? '').toString().replaceAll('null', '').trim();
    final turno = (alumno['turno'] ?? 'No especificado').toString().replaceAll('null', '').trim();
    final legajo = (alumno['legajo'] ?? 'No asignado').toString().replaceAll('null', '').trim();
    final folio = (alumno['folio'] ?? 'No asignado').toString().replaceAll('null', '').trim();
    final telefono = (alumno['telefono'] ?? 'No registrado').toString().replaceAll('null', '').trim();
    final fechaNac = (alumno['fecha_nacimiento'] ?? 'No registrada').toString().replaceAll('null', '').trim();
    final grupoTaller = (alumno['grupo_taller'] ?? 'No asignado').toString().replaceAll('null', '').trim();

    final estadoAcademico = (alumno['estado_academico'] ?? 'regular').toString().toLowerCase();
    final esExAlumno = estadoAcademico == 'egresado' || estadoAcademico == 'baja' || estadoAcademico == 'inactivo';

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
            void loadFiles() {
              ApiClient.getSchoolData(apiUrl, '/archivos/alumno/$alumnoId', token).then((data) {
                setModalState(() {
                  files = data;
                  loadingFiles = false;
                });
              }).catchError((_) {
                setModalState(() => loadingFiles = false);
              });
            }

            if (loadingFiles) {
              loadFiles();
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                SchoolTheme.safeBottomPadding(context, extra: 20),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Encabezado
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      fullName,
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                                      ),
                                    ),
                                  ),
                                  if (esExAlumno)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFA855F7).withOpacity(0.18),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: const Color(0xFFA855F7)),
                                      ),
                                      child: Text(
                                        estadoAcademico.toUpperCase(),
                                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFA855F7)),
                                      ),
                                    ),
                                ],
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

                    // Badges
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _buildStatusBadge(
                          label: estadoAcademico.toUpperCase(),
                          icon: Icons.school_rounded,
                          color: _getAcademicoColor(estadoAcademico),
                        ),
                        if (esExAlumno)
                          _buildStatusBadge(
                            label: 'ARCHIVO HISTÓRICO',
                            icon: Icons.archive_rounded,
                            color: const Color(0xFFA855F7),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(),

                    // SECCIÓN: DATOS PERSONALES
                    _buildSectionHeader('Datos Personales', Icons.person_rounded),
                    const SizedBox(height: 8),
                    _buildInfoRow('Nombre Completo:', fullName, isDark),
                    _buildInfoRow('DNI:', dni, isDark),
                    _buildInfoRow('Fecha de Nacimiento:', fechaNac, isDark),
                    _buildInfoRow('Teléfono de Contacto:', telefono, isDark),

                    const SizedBox(height: 14),
                    const Divider(),

                    // SECCIÓN: DATOS ACADÉMICOS
                    _buildSectionHeader(esExAlumno ? 'Datos del Archivo Histórico' : 'Datos Académicos', Icons.menu_book_rounded),
                    const SizedBox(height: 8),
                    _buildInfoRow(esExAlumno ? 'Último Curso y División:' : 'Curso y División:', '$curso $division'.trim(), isDark),
                    _buildInfoRow('Turno:', turno, isDark),
                    _buildInfoRow('N° de Legajo:', legajo, isDark),
                    _buildInfoRow('Folio / Libro:', folio, isDark),
                    if (grupoTaller.isNotEmpty)
                      _buildInfoRow(esExAlumno ? 'Especialidad / Título:' : 'Grupo de Taller:', grupoTaller, isDark),

                    const SizedBox(height: 14),
                    const Divider(),

                    // SECCIÓN: DOCUMENTACIÓN DE LEGAJO ESCOLAR
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildSectionHeader('Documentos del Legajo', Icons.folder_shared_rounded),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: SchoolTheme.electricCyan,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          icon: const Icon(Icons.upload_file_rounded, size: 16),
                          label: const Text('Subir Archivo', style: TextStyle(fontWeight: FontWeight.bold)),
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
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.folder_open_rounded, size: 36, color: isDark ? Colors.white38 : Colors.grey),
                            const SizedBox(height: 6),
                            Text(
                              'No hay documentos ni certificados adjuntos en este legajo.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600),
                            ),
                            const SizedBox(height: 8),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: SchoolTheme.electricBlue,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              ),
                              icon: const Icon(Icons.upload_file_rounded, size: 16),
                              label: const Text('Cargar Primer Documento', style: TextStyle(fontSize: 12)),
                              onPressed: () async {
                                await _pickAndUploadLegajo(alumnoId, apiUrl, token);
                                setModalState(() {
                                  loadingFiles = true;
                                });
                              },
                            ),
                          ],
                        ),
                      )
                    else
                      ...files.map((f) {
                        final fName = f['nombre_archivo'] ?? 'Archivo';
                        final fileId = f['id'];
                        final fileUrl = '$apiUrl/archivos/file/$fileId';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade200),
                          ),
                          child: ListTile(
                            dense: true,
                            leading: const Icon(Icons.description_outlined, color: SchoolTheme.electricCyan),
                            title: Text(fName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_red_eye_rounded, size: 18),
                                  tooltip: 'Previsualizar',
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
                                  tooltip: 'Descargar',
                                  onPressed: () async {
                                    final uri = Uri.parse(fileUrl);
                                    if (await canLaunchUrl(uri)) {
                                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      }),

                    const SizedBox(height: 16),
                    // Botón para ir a modificar desde la misma ficha
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SchoolTheme.electricBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                      ),
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: Text(
                        esExAlumno ? 'Modificar Datos de este Ex Alumno' : 'Modificar Información de este Alumno',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: () {
                        Navigator.pop(context); // Cierra ficha
                        _showEditStudentModal(alumno, apiUrl, token); // Abre modal de edición
                      },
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

  // ---------------------------------------------------------------------------
  // SUBIR DOCUMENTO DE LEGAJO (COMPATIBLE CON EX ALUMNOS Y REGULARES)
  // ---------------------------------------------------------------------------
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
              SnackBar(
                content: Text('Documento "$fileName" adjuntado al legajo con éxito.'),
                backgroundColor: SchoolTheme.success,
              ),
            );
          }
        } else {
          throw Exception('Código del servidor: ${response.statusCode}');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al subir documento: $e'),
            backgroundColor: SchoolTheme.danger,
          ),
        );
      }
    }
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: SchoolTheme.electricCyan),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : '-',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? SchoolTheme.textPrimary : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 2: TRÁMITES Y CERTIFICADOS
  // ---------------------------------------------------------------------------
  Widget _buildTramitesTab(bool isDark, String apiUrl, String token) {
    if (_isLoadingTramites) {
      return const Center(child: CircularProgressIndicator(color: SchoolTheme.electricCyan));
    }

    return RefreshIndicator(
      onRefresh: _loadTramites,
      color: SchoolTheme.electricCyan,
      child: _tramites.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.assignment_turned_in_rounded,
                      size: 56,
                      color: isDark ? Colors.white24 : Colors.grey.withOpacity(0.4),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No hay trámites pendientes en este momento.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: _loadTramites,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Actualizar'),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                SchoolTheme.safeBottomPadding(context, extra: 24),
              ),
              itemCount: _tramites.length,
              itemBuilder: (context, index) {
                final tramite = _tramites[index];
                final id = tramite['id'];
                final alumnoNombre = tramite['alumno_nombre'] ?? 'Alumno';
                final alumnoDni = tramite['alumno_dni'] ?? '';
                final tipoTramite = tramite['tipo_tramite'] ?? 'Trámite';
                final fecha = tramite['fecha_solicitud'] ?? '';
                final estado = (tramite['estado'] ?? 'Pendiente').toString();

                Color estadoColor;
                if (estado.toLowerCase() == 'listo') {
                  estadoColor = SchoolTheme.success;
                } else if (estado.toLowerCase() == 'en proceso') {
                  estadoColor = SchoolTheme.warning;
                } else {
                  estadoColor = SchoolTheme.electricCyan;
                }

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: SchoolTheme.cardDecoration(isDark: isDark),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              tipoTramite,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: estadoColor.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: estadoColor.withOpacity(0.4)),
                              ),
                              child: Text(
                                estado.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: estadoColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$alumnoNombre  •  DNI: $alumnoDni',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                          ),
                        ),
                        if (fecha.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Solicitado el: $fecha',
                            style: TextStyle(fontSize: 11, color: isDark ? Colors.white38 : Colors.grey),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            PopupMenuButton<String>(
                              tooltip: 'Cambiar estado del trámite',
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              onSelected: (newEstado) async {
                                try {
                                  await ApiClient.putSchoolData(
                                    apiUrl,
                                    '/oficina/tramites/$id/estado',
                                    {'estado': newEstado},
                                    token,
                                  );
                                  _loadTramites();
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Error: $e'), backgroundColor: SchoolTheme.danger),
                                    );
                                  }
                                }
                              },
                              itemBuilder: (ctx) => ['Pendiente', 'En Proceso', 'Listo'].map((st) {
                                return PopupMenuItem(value: st, child: Text(st));
                              }).toList(),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  border: Border.all(color: SchoolTheme.electricBlue),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.edit_note_rounded, size: 14, color: SchoolTheme.electricCyan),
                                    SizedBox(width: 4),
                                    Text('Cambiar Estado', style: TextStyle(fontSize: 11, color: SchoolTheme.electricCyan)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  // Helpers visuales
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
        return const Color(0xFFA855F7);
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
}
