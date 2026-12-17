import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import '../../providers/auth_provider.dart';
import '../../models/school.dart';
import '../../core/api/api_client.dart';
import 'materia_detail_screen.dart';
import 'carpetas_screen.dart';
import 'mis_notas_view.dart';
import 'oficina_alumnos_view.dart';
import 'secretaria_view.dart';
import 'profesor_evaluaciones_modal.dart';
import 'preceptor_boletines_modal.dart';
import '../../widgets/classroom/classroom_subject_card.dart';
import '../drive/file_preview_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import '../../core/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;
import '../../models/user.dart';
import '../../core/theme/school_theme.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _activeDashboardId = 'alumno'; // Default active dashboard
  String _activeDashboardLabel = 'Panel Alumno';
  
  // States for dynamic data fetching
  bool _isDataLoading = false;
  List<dynamic> _fetchedData = [];
  List<dynamic> _adminRoles = [];
  String? _dataError;
  int _selectedFilterRoleId = 0; // 0 = Todos, or Role ID from DB
  bool _isAttemptingReauth = false;

  // Listas de datos para el modulo de panol
  List<dynamic> _panolTools = [];
  List<dynamic> _panolOrders = [];
  List<dynamic> _panolLoans = [];

  // Listas de datos para el modulo de alumno
  List<dynamic> _alumnoSubjects = [];
  List<dynamic> _alumnoTasks = [];
  List<dynamic> _alumnoBookLoans = [];
  Map<String, dynamic>? _currentTeacherProfile;
  List<dynamic> _teacherActiveLoans = [];
  final Map<String, bool> _expandedCourses = {};

  // Listas de datos para el modulo de biblioteca
  List<dynamic> _bibliotecaBooks = [];
  List<dynamic> _bibliotecaLoans = [];

  // Listas de datos para el modulo de preceptor
  List<dynamic> _preceptorCourses = [];
  List<dynamic> _preceptorStudents = [];
  bool _showAllCoursesCoverage = false;

  // Listas de datos para el modulo de admin
  List<dynamic> _adminCourses = [];
  List<dynamic> _adminTeachers = [];
  List<dynamic> _adminSubjects = [];
  List<dynamic> _adminNotifications = [];
  bool _loadingAdminNotifications = false;

  // Buscador de alumnos
  final _studentSearchController = TextEditingController();
  String _studentSearchQuery = '';

  // Controladores para creación de alumnos (Oficina)
  final _newStudentFormKey = GlobalKey<FormState>();
  final _studentNameController = TextEditingController();
  final _studentLastNameController = TextEditingController();
  final _studentDniController = TextEditingController();
  final _studentLegajoController = TextEditingController();
  final _studentCursoController = TextEditingController();

  // Controladores para creación de tareas (Profesor)
  final _newTaskFormKey = GlobalKey<FormState>();
  final _taskTitleController = TextEditingController();
  final _taskDescController = TextEditingController();

  // Controladores para pedido de pañol (Profesor)
  final _toolDescriptionController = TextEditingController();

  // Settings states
  final _changePasswordFormKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _pushNotificationsEnabled = true;

  // Notificaciones del sistema
  List<dynamic> _systemNotifications = [];
  int _unreadNotificationCount = 0;
  List<dynamic> _allSchools = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      if (auth.dashboards.isNotEmpty) {
        setState(() {
          _activeDashboardId = auth.dashboards.first['id'] ?? 'alumno';
          _activeDashboardLabel = auth.dashboards.first['label'] ?? 'Panel Alumno';
        });
      }
      _loadActiveDashboardData();

      // Verificar tareas pendientes del perfil y cambio obligatorio de clave
      final user = auth.currentUser;
      if (user != null) {
        if (user.mustChangePassword) {
          Future.delayed(const Duration(milliseconds: 700), () {
            if (mounted) {
              _showMandatoryChangePasswordDialog(context, auth);
            }
          });
        } else {
          final hasPendingTasks = user.dni == null || user.dni!.isEmpty || 
                                  user.domicilio == null || user.domicilio!.isEmpty || 
                                  user.fechaNacimiento == null || user.fechaNacimiento!.isEmpty || 
                                  !user.acceptedTerms;
          if (hasPendingTasks) {
            Future.delayed(const Duration(milliseconds: 1200), () {
              if (mounted) {
                _showCompleteProfileDialog(context, auth);
              }
            });
          }
        }
      }
    });
  }

  @override
  void dispose() {
    NotificationService().stopPolling();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _studentSearchController.dispose();
    _studentNameController.dispose();
    _studentLastNameController.dispose();
    _studentDniController.dispose();
    _studentLegajoController.dispose();
    _studentCursoController.dispose();
    _taskTitleController.dispose();
    _taskDescController.dispose();
    _toolDescriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadActiveDashboardData() async {
    if (_activeDashboardId == 'ajustes' || _activeDashboardId == 'superadmin' || _activeDashboardId == 'ofalumnos' || _activeDashboardId == 'oficina_alumnos' || _activeDashboardId == 'secretaria' || _activeDashboardId == 'mis_notas') {
      setState(() {
        _isDataLoading = false;
        _fetchedData = [];
        _dataError = null;
      });
      return;
    }

    setState(() {
      _isDataLoading = true;
      _fetchedData = [];
      _dataError = null;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final url = auth.currentSchool?.apiUrl;
    final token = auth.schoolToken;

    if (_allSchools.isEmpty && (auth.currentUser?.roleName == 'superadmin' || auth.currentUser?.email == 'alejogarcia.dev@gmail.com')) {
      try {
        final schoolsList = await Supabase.instance.client
            .from('schools')
            .select()
            .eq('is_active', true);
        setState(() {
          _allSchools = schoolsList;
        });
      } catch (e) {
        debugPrint('Error al cargar lista de colegios: $e');
      }
    }

    if (url == null || token == null) {
      setState(() {
        _isDataLoading = false;
        _dataError = 'Credenciales no configuradas';
      });
      return;
    }

    // Iniciar sondeo de notificaciones y cargar listado inicial
    NotificationService().startPolling(url, token);
    NotificationService().onNewNotification = () {
      _fetchSystemNotifications();
    };
    _fetchSystemNotifications();

    try {
      if (_activeDashboardId == 'admin' || _activeDashboardId == 'superadmin') {
        // Fetch users for admin dashboard
        final users = await ApiClient.getSchoolData(url, '/users/', token);
        List<dynamic> roles = [];
        List<dynamic> courses = [];
        List<dynamic> teachers = [];
        List<dynamic> subjects = [];
        try {
          roles = await ApiClient.getSchoolData(url, '/roles', token);
        } catch (e) {
          debugPrint('Error loading roles: $e');
        }
        try {
          courses = await ApiClient.getSchoolData(url, '/cursos/', token);
        } catch (e) {
          debugPrint('Error loading courses: $e');
        }
        try {
          teachers = await ApiClient.getSchoolData(url, '/profesores/', token);
        } catch (e) {
          debugPrint('Error loading teachers: $e');
        }
        try {
          subjects = await ApiClient.getSchoolData(url, '/materias/', token);
        } catch (e) {
          debugPrint('Error loading materias: $e');
        }
        List<dynamic> adminNotifs = [];
        try {
          adminNotifs = await ApiClient.getSchoolData(url, '/notifications/admin-list?limit=60', token);
        } catch (e) {
          debugPrint('Error loading admin notifications: $e');
        }
        setState(() {
          _fetchedData = users;
          _adminRoles = roles;
          _adminCourses = courses;
          _adminTeachers = teachers;
          _adminSubjects = subjects;
          _adminNotifications = adminNotifs;
          _isDataLoading = false;
        });
      } else if (_activeDashboardId == 'ofalumnos' || _activeDashboardId == 'oficina_alumnos') {
        // Fetch alumnos for office dashboard
        final alumnos = await ApiClient.getSchoolData(url, '/alumnos/', token);
        setState(() {
          _fetchedData = alumnos;
          _isDataLoading = false;
        });
      } else if (_activeDashboardId == 'panol') {
        final loans = await ApiClient.getSchoolData(url, '/loans/', token);
        List<dynamic> tools = [];
        List<dynamic> orders = [];
        try {
          tools = await ApiClient.getSchoolData(url, '/categories/tools/', token);
        } catch (e) {
          debugPrint('Error al cargar herramientas: $e');
        }
        try {
          orders = await ApiClient.getSchoolData(url, '/orders/pending', token);
        } catch (e) {
          try {
            orders = await ApiClient.getSchoolData(url, '/orders/my', token);
          } catch (err) {
            debugPrint('Error al cargar pedidos: $err');
          }
        }
        setState(() {
          _panolLoans = loans;
          _panolTools = tools;
          _panolOrders = orders;
          _fetchedData = loans;
          _isDataLoading = false;
        });
      } else if (_activeDashboardId == 'alumno') {
        try {
          final materias = await ApiClient.getSchoolData(url, '/materias/', token);
          List<dynamic> tasks = [];
          List<dynamic> bookLoans = [];
          try {
            tasks = await ApiClient.getSchoolData(url, '/campus/tareas/', token);
          } catch (e) {
            debugPrint('Error al cargar tareas de alumno: $e');
          }
          try {
            bookLoans = await ApiClient.getSchoolData(url, '/biblioteca/prestamos/', token);
          } catch (e) {
            debugPrint('Error al cargar prestamos de libros: $e');
          }

          // Guardar en caché local
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('cached_alumno_materias', jsonEncode(materias));
            await prefs.setString('cached_alumno_tasks', jsonEncode(tasks));
            await prefs.setString('cached_alumno_loans', jsonEncode(bookLoans));
          } catch (_) {}

          setState(() {
            _alumnoSubjects = materias;
            _alumnoTasks = tasks;
            _alumnoBookLoans = bookLoans;
            _fetchedData = materias;
            _isDataLoading = false;
          });
        } catch (e) {
          // Intentar recuperar de caché en caso de fallo de red
          final prefs = await SharedPreferences.getInstance();
          final cachedMaterias = prefs.getString('cached_alumno_materias');
          final cachedTasks = prefs.getString('cached_alumno_tasks');
          final cachedLoans = prefs.getString('cached_alumno_loans');

          if (cachedMaterias != null) {
            final materias = jsonDecode(cachedMaterias) as List<dynamic>;
            final tasks = cachedTasks != null ? (jsonDecode(cachedTasks) as List<dynamic>) : [];
            final bookLoans = cachedLoans != null ? (jsonDecode(cachedLoans) as List<dynamic>) : [];

            setState(() {
              _alumnoSubjects = materias;
              _alumnoTasks = tasks;
              _alumnoBookLoans = bookLoans.where((p) => p['user_id'] == auth.currentUser?.id).toList();
              _fetchedData = materias;
              _isDataLoading = false;
            });

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Sin conexión. Cargando datos locales guardados.'),
                  duration: Duration(seconds: 4),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          } else {
            rethrow;
          }
        }
      } else if (_activeDashboardId == 'biblioteca') {
        final books = await ApiClient.getSchoolData(url, '/biblioteca/libros/', token);
        final loans = await ApiClient.getSchoolData(url, '/biblioteca/prestamos/', token);
        setState(() {
          _bibliotecaBooks = books;
          _bibliotecaLoans = loans;
          _fetchedData = books;
          _isDataLoading = false;
        });
      } else if (_activeDashboardId == 'profesor') {
        List<dynamic> materias = [];
        List<dynamic> myOrders = [];
        Map<String, dynamic>? profile;
        
        try {
          materias = await ApiClient.getSchoolData(url, '/materias/', token);
        } catch (e) {
          debugPrint('Error al cargar materias de profesor: $e');
        }

        try {
          myOrders = await ApiClient.getSchoolData(url, '/orders/my', token);
        } catch (e) {
          debugPrint('Error al cargar pedidos de profesor: $e');
        }

        List<dynamic> activeLoans = [];
        try {
          activeLoans = await ApiClient.getSchoolData(url, '/loans/active/by-professor', token);
        } catch (e) {
          debugPrint('Error al cargar préstamos de profesor: $e');
        }
        
        try {
          profile = await ApiClient.getSchoolMapData(url, '/profesores/me/', token);
        } catch (e) {
          debugPrint('Error al cargar perfil de profesor: $e');
        }
        
        setState(() {
          _currentTeacherProfile = profile;
          _panolOrders = myOrders;
          _teacherActiveLoans = activeLoans;
          _fetchedData = materias;
          _isDataLoading = false;
        });
      } else if (_activeDashboardId == 'preceptor') {
        _syncPendingAttendance();
        try {
          final courses = await ApiClient.getSchoolData(url, '/cursos/', token);
          _preceptorCourses = courses;
          _preceptorStudents = [];
          for (var c in courses) {
            try {
              final studentsData = await ApiClient.getSchoolData(url, '/asistencias/curso/${c['nombre']}', token);
              for (var s in studentsData) {
                s['course_id'] = c['id'];
                _preceptorStudents.add(s);
              }
            } catch (e) {
              debugPrint('Error al cargar alumnos de curso ${c['nombre']}: $e');
            }
          }
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('cached_preceptor_courses', jsonEncode(_preceptorCourses));
          await prefs.setString('cached_preceptor_students', jsonEncode(_preceptorStudents));

          setState(() {
            _fetchedData = _preceptorCourses;
            _isDataLoading = false;
          });
        } catch (e) {
          final prefs = await SharedPreferences.getInstance();
          final cCourses = prefs.getString('cached_preceptor_courses');
          final cStudents = prefs.getString('cached_preceptor_students');
          if (cCourses != null && cStudents != null) {
            setState(() {
              _preceptorCourses = jsonDecode(cCourses) as List<dynamic>;
              _preceptorStudents = jsonDecode(cStudents) as List<dynamic>;
              _fetchedData = _preceptorCourses;
              _isDataLoading = false;
            });
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Sin conexión. Cargando cursos y alumnos guardados en modo offline.'),
                  duration: Duration(seconds: 4),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          } else {
            rethrow;
          }
        }
      } else {
        setState(() {
          _isDataLoading = false;
        });
      }
    } catch (e) {
      final errorMsg = e.toString().replaceFirst('Exception: ', '');
      if (errorMsg.contains('401') && !_isAttemptingReauth) {
        _isAttemptingReauth = true;
        final reauthSuccess = await auth.silentReauthenticate();
        if (reauthSuccess) {
          _isAttemptingReauth = false;
          return _loadActiveDashboardData();
        }
      }
      _isAttemptingReauth = false;
      setState(() {
        _dataError = errorMsg.contains('401')
            ? 'La sesión expiró. Puedes refrescar o volver a ingresar desde el perfil.'
            : errorMsg;
        _isDataLoading = false;
      });
    }
  }

  Future<void> _saveOfflineAttendance(Map<String, dynamic> payload, String courseName) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      List<String> pendingQueue = prefs.getStringList('pending_attendance_queue') ?? [];
      
      final offlineItem = {
        'courseName': courseName,
        'timestamp': DateTime.now().toIso8601String(),
        'payload': payload,
      };
      
      pendingQueue.add(jsonEncode(offlineItem));
      await prefs.setStringList('pending_attendance_queue', pendingQueue);
      _syncPendingAttendance();
    } catch (e) {
      debugPrint('Error al guardar asistencia offline: $e');
    }
  }

  Future<void> _syncPendingAttendance() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      List<String> pendingQueue = prefs.getStringList('pending_attendance_queue') ?? [];
      if (pendingQueue.isEmpty) return;

      final auth = Provider.of<AuthProvider>(context, listen: false);
      final apiUrl = auth.currentSchool?.apiUrl;
      final token = auth.schoolToken;
      if (apiUrl == null || token == null) return;

      List<String> remainingQueue = [];
      int syncedCount = 0;

      for (var itemStr in pendingQueue) {
        try {
          final item = jsonDecode(itemStr) as Map<String, dynamic>;
          final payload = item['payload'] as Map<String, dynamic>;
          await ApiClient.postSchoolData(apiUrl, '/asistencias/lote', payload, token);
          syncedCount++;
        } catch (e) {
          remainingQueue.add(itemStr);
        }
      }

      await prefs.setStringList('pending_attendance_queue', remainingQueue);

      if (syncedCount > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ ¡Sincronizado! Se subieron $syncedCount tomadas de asistencia pendientes al sistema.'),
            backgroundColor: Colors.green.shade800,
            duration: const Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error sincronizando asistencia offline: $e');
    }
  }

  Future<void> _fetchSystemNotifications() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final url = auth.currentSchool?.apiUrl;
    final token = auth.schoolToken;
    if (url == null || token == null) return;
    try {
      final notifs = await ApiClient.getSchoolData(url, '/notifications', token);
      final countRes = await ApiClient.getSchoolMapData(url, '/notifications/count', token);
      setState(() {
        _systemNotifications = notifs;
        _unreadNotificationCount = countRes['unread'] ?? 0;
      });
    } catch (e) {
      debugPrint('Error fetching system notifications: $e');
    }
  }

  Future<void> _fetchAdminNotifications() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final url = auth.currentSchool?.apiUrl;
    final token = auth.schoolToken;
    if (url == null || token == null) return;
    setState(() => _loadingAdminNotifications = true);
    try {
      final notifs = await ApiClient.getSchoolData(url, '/notifications/admin-list?limit=60', token);
      setState(() {
        _adminNotifications = notifs;
        _loadingAdminNotifications = false;
      });
    } catch (e) {
      debugPrint('Error fetching admin notifications: $e');
      setState(() => _loadingAdminNotifications = false);
    }
  }

  void _showNotificationsBottomSheet() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final primaryColor = auth.getPrimaryColor();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: isDark ? const Color(0xFF1E2024) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateSheet) {
            return Container(
              padding: EdgeInsets.fromLTRB(16, 16, 16, SchoolTheme.safeBottomPadding(context, extra: 16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Notificaciones',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      if (_systemNotifications.any((n) => n['read'] == false))
                        TextButton(
                          onPressed: () async {
                            for (var n in _systemNotifications) {
                              if (n['read'] == false) {
                                try {
                                  await ApiClient.postSchoolData(apiUrl, '/notifications/${n['id']}/read', {}, token);
                                } catch (_) {}
                              }
                            }
                            await _fetchSystemNotifications();
                            setStateSheet(() {});
                            setState(() {});
                          },
                          child: const Text('Marcar todo como leído'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _systemNotifications.isEmpty
                        ? const Center(
                            child: Text('No tienes notificaciones.'),
                          )
                        : ListView.separated(
                            itemCount: _systemNotifications.length,
                            separatorBuilder: (_, __) => const Divider(),
                            itemBuilder: (context, index) {
                              final notif = _systemNotifications[index];
                              final isRead = notif['read'] == true;
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: isRead ? Colors.grey.withOpacity(0.1) : primaryColor.withOpacity(0.1),
                                  child: Icon(
                                    notif['type'] == 'tarea' ? Icons.assignment_rounded : Icons.info_rounded,
                                    color: isRead ? Colors.grey : primaryColor,
                                  ),
                                ),
                                title: Text(
                                  notif['title'] ?? 'Aviso',
                                  style: TextStyle(
                                    fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(notif['message'] ?? ''),
                                trailing: !isRead
                                    ? Container(
                                        width: 8,
                                        height: 8,
                                        decoration: const BoxDecoration(
                                          color: Colors.blue,
                                          shape: BoxShape.circle,
                                        ),
                                      )
                                    : null,
                                onTap: () async {
                                  if (!isRead) {
                                    try {
                                      await ApiClient.postSchoolData(apiUrl, '/notifications/${notif['id']}/read', {}, token);
                                      await _fetchSystemNotifications();
                                      setStateSheet(() {});
                                      setState(() {});
                                    } catch (_) {}
                                  }
                                },
                              );
                            },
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

  IconData _getDashboardIcon(String id) {
    switch (id) {
      case 'admin':
      case 'superadmin':
        return Icons.admin_panel_settings_rounded;
      case 'profesor':
        return Icons.school_rounded;
      case 'preceptor':
        return Icons.assignment_ind_rounded;
      case 'alumno':
        return Icons.person_rounded;
      case 'mis_notas':
        return Icons.grade_rounded;
      case 'panol':
        return Icons.handyman_rounded;
      case 'biblioteca':
        return Icons.local_library_rounded;
      case 'secretaria':
        return Icons.assignment_ind_rounded;
      case 'ofalumnos':
      case 'oficina_alumnos':
        return Icons.badge_rounded;
      default:
        return Icons.dashboard_rounded;
    }
  }

  void _showDashboardSwitcher() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: isDark ? SchoolTheme.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: SchoolTheme.electricBlue.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.swap_horiz_rounded, color: SchoolTheme.electricCyan, size: 20),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'Cambiar de Panel',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: SchoolTheme.textPrimary),
                    ),
                  ],
                ),
              ),
              const Divider(color: SchoolTheme.borderSubtle, height: 1),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                  itemCount: auth.dashboards.length,
                  itemBuilder: (context, index) {
                    final db = auth.dashboards[index];
                    final id = db['id'];
                    final label = db['label'] ?? 'Panel';
                    final isSelected = id == _activeDashboardId;
                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: isSelected ? SchoolTheme.electricBlue.withOpacity(0.12) : Colors.transparent,
                      ),
                      child: ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        leading: Icon(_getDashboardIcon(id), color: isSelected ? SchoolTheme.electricCyan : SchoolTheme.textSecondary),
                        title: Text(
                          label,
                          style: TextStyle(
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected ? SchoolTheme.textPrimary : SchoolTheme.textSecondary,
                          ),
                        ),
                        trailing: isSelected ? const Icon(Icons.check_circle_rounded, color: SchoolTheme.electricCyan) : null,
                        onTap: () {
                          Navigator.pop(context);
                          if (!isSelected) {
                            setState(() {
                              _activeDashboardId = id;
                              _activeDashboardLabel = label;
                            });
                            _loadActiveDashboardData();
                          }
                        },
                      ),
                    );
                  },
                ),
              ),
              const Divider(color: SchoolTheme.borderSubtle, height: 1),
              Padding(
                padding: EdgeInsets.only(
                  left: 8,
                  right: 8,
                  top: 4,
                  bottom: SchoolTheme.safeBottomPadding(context, extra: 4),
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: const Icon(Icons.exit_to_app_rounded, color: SchoolTheme.danger),
                  title: const Text('Cerrar Sesión', style: TextStyle(color: SchoolTheme.danger, fontWeight: FontWeight.bold)),
                  onTap: () {
                    Navigator.pop(context);
                    auth.logout();
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _submitChangePassword(Color primaryColor) async {
    if (!_changePasswordFormKey.currentState!.validate()) return;
    
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    
    if (apiUrl.isEmpty || token.isEmpty) return;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );
    
    try {
      // 1. Cambiar contraseña en el backend local de la escuela
      await ApiClient.putSchoolData(
        apiUrl,
        '/auth/me/change-password',
        {
          'current_password': _currentPasswordController.text,
          'new_password': _newPasswordController.text,
        },
        token,
      );
      
      // 2. Si el usuario es un alumno, también actualizar la contraseña en Supabase
      final bool isStudent = auth.currentUser?.roleName.toLowerCase() == 'alumno';
      if (isStudent && auth.currentUser?.email != null) {
        try {
          await Supabase.instance.client
              .from('alumnos')
              .update({'contrasena': _newPasswordController.text})
              .eq('correo_electronico', auth.currentUser!.email);
        } catch (se) {
          debugPrint('Error al actualizar contraseña en Supabase: $se');
        }
      }
      
      // Actualizar la contraseña en la caché local
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cached_login_password', _newPasswordController.text);
      
      Navigator.pop(context); // Cerrar loading dialog
      
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Contraseña Actualizada'),
          content: const Text('Tu contraseña ha sido cambiada correctamente.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _currentPasswordController.clear();
                _newPasswordController.clear();
                _confirmPasswordController.clear();
              },
              child: Text('Aceptar', style: TextStyle(color: primaryColor)),
            )
          ],
        ),
      );
    } catch (e) {
      Navigator.pop(context); // Cerrar loading dialog
      
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Error'),
          content: Text('No se pudo cambiar la contraseña. Asegúrate de que la contraseña actual sea la correcta.\nDetalle: ${e.toString().replaceFirst('Exception: ', '')}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Aceptar'),
            )
          ],
        ),
      );
    }
  }

  Widget _buildLoadingIndicator(BuildContext context, Color primaryColor, String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: CircularProgressIndicator(
                  strokeWidth: 3.5,
                  valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                  backgroundColor: primaryColor.withOpacity(0.1),
                ),
              ),
              Icon(
                Icons.school_rounded,
                size: 28,
                color: primaryColor,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            message,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white.withOpacity(0.9)
                  : Colors.black87,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Obteniendo información actualizada...',
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white38
                  : Colors.black38,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;
    final school = auth.currentSchool;
    final primaryColor = auth.getPrimaryColor();
    final secondaryColor = auth.getSecondaryColor();

    if (user == null || school == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).brightness == Brightness.dark ? SchoolTheme.bgDark : const Color(0xFFF3F4F6),
        body: _buildLoadingIndicator(context, primaryColor, 'Iniciando sesión...'),
      );
    }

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _activeDashboardLabel,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            if (school.name.isNotEmpty)
              Text(
                school.name,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? SchoolTheme.textSecondary : Colors.white70,
                  fontWeight: FontWeight.normal,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_rounded, color: Colors.white),
                onPressed: () {
                  _showNotificationsBottomSheet();
                },
              ),
              if (_unreadNotificationCount > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: SchoolTheme.warning,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      '$_unreadNotificationCount',
                      style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.swap_horiz_rounded, color: Colors.white),
            onPressed: () {
              _showDashboardSwitcher();
            },
            tooltip: 'Cambiar de Panel',
          ),
        ],
      ),
      drawer: Drawer(
        backgroundColor: isDark ? SchoolTheme.surfaceDark : Colors.white,
        child: Column(
          children: [
            // Custom Designed School Header with top notch safe area
            Container(
              width: double.infinity,
              padding: EdgeInsets.only(
                top: SchoolTheme.topInset(context) + 16,
                left: 20,
                right: 20,
                bottom: 20,
              ),
              decoration: BoxDecoration(
                color: isDark ? SchoolTheme.surfaceElevated : primaryColor,
                border: Border(
                  bottom: BorderSide(
                    color: isDark ? SchoolTheme.borderSubtle : Colors.black12,
                    width: 1,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark ? SchoolTheme.electricBlue : Colors.white,
                            width: 2,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor: isDark ? SchoolTheme.surfaceSubtle : Colors.white,
                          child: Text(
                            user.name.isNotEmpty ? user.name.substring(0, 1).toUpperCase() : 'U',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: isDark ? SchoolTheme.electricCyan : primaryColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Colors.white,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              user.email,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withOpacity(0.85),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: isDark ? SchoolTheme.electricBlue.withOpacity(0.18) : Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isDark ? SchoolTheme.electricBlue.withOpacity(0.35) : Colors.white.withOpacity(0.4),
                                ),
                              ),
                              child: Text(
                                user.roleName.toUpperCase(),
                                style: TextStyle(
                                  color: isDark ? SchoolTheme.electricCyan : Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            
            // Sección de Tareas Pendientes (debajo del perfil en el Drawer)
            if (user != null && (user.dni == null || user.dni!.isEmpty || 
                                user.domicilio == null || user.domicilio!.isEmpty || 
                                user.fechaNacimiento == null || user.fechaNacimiento!.isEmpty || 
                                !user.acceptedTerms))
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SchoolTheme.warning.withOpacity(0.12),
                  border: Border.all(color: SchoolTheme.warning.withOpacity(0.4)),
                  borderRadius: SchoolTheme.cardRadius,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.warning_amber_rounded, color: SchoolTheme.warning, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'Tareas Pendientes',
                          style: TextStyle(fontWeight: FontWeight.bold, color: SchoolTheme.warning, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Por favor, complete sus datos y acepte los términos.',
                      style: TextStyle(fontSize: 11, color: isDark ? SchoolTheme.textSecondary : Colors.black87),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 36,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: SchoolTheme.warning,
                          foregroundColor: Colors.black87,
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                        ),
                        onPressed: () {
                          Navigator.pop(context); // cerrar drawer
                          _showCompleteProfileDialog(context, auth);
                        },
                        child: const Text('Completar Datos', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ),
                  ],
                ),
              ),
            
            // Drawer Menu List representing panels
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  ...auth.dashboards.map((db) {
                    final id = db['id'] as String;
                    final label = db['label'] as String;
                    final isSelected = _activeDashboardId == id;

                    // Filtrado dinámico basado en la configuración de Plugins del backend
                    if (school.modulesEnabled != null) {
                      bool isEnabled = true;
                      if (id == 'panol' && school.modulesEnabled!['panol'] == false) {
                        isEnabled = false;
                      } else if (id == 'alumno' && school.modulesEnabled!['campus'] == false) {
                        isEnabled = false;
                      } else if (id == 'profesor' && school.modulesEnabled!['profesores'] == false && school.modulesEnabled!['materias'] == false) {
                        isEnabled = false;
                      } else if ((id == 'ofalumnos' || id == 'oficina_alumnos') && school.modulesEnabled!['oficina_alumnos'] == false && school.modulesEnabled!['alumnos'] == false) {
                        isEnabled = false;
                      }
                      if (!isEnabled) {
                        return const SizedBox.shrink();
                      }
                    }

                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: isSelected
                            ? (isDark ? SchoolTheme.electricBlue.withOpacity(0.12) : primaryColor.withOpacity(0.1))
                            : Colors.transparent,
                        border: isSelected && isDark ? Border.all(color: SchoolTheme.borderHighlight) : null,
                      ),
                      child: ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        leading: Icon(
                          _getDashboardIcon(id),
                          color: isSelected
                              ? (isDark ? SchoolTheme.electricCyan : primaryColor)
                              : (isDark ? SchoolTheme.textSecondary : Colors.black54),
                        ),
                        title: Text(
                          label,
                          style: TextStyle(
                            color: isSelected
                                ? (isDark ? SchoolTheme.textPrimary : primaryColor)
                                : (isDark ? SchoolTheme.textSecondary : Colors.black87),
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            fontSize: 14,
                          ),
                        ),
                        onTap: () {
                          setState(() {
                            _activeDashboardId = id;
                            _activeDashboardLabel = label;
                          });
                          Navigator.pop(context); // Close drawer
                          _loadActiveDashboardData();
                        },
                      ),
                    );
                  }),
                  
                  // Drive option
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      leading: Icon(
                        Icons.cloud_queue_rounded,
                        color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                      ),
                      title: Text(
                        'Mis Archivos (Drive)',
                        style: TextStyle(
                          color: isDark ? SchoolTheme.textSecondary : Colors.black87,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(context); // Close drawer
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const CarpetasScreen()),
                        );
                      },
                    ),
                  ),

                  // Settings option
                  const Divider(color: SchoolTheme.borderSubtle, height: 16),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: _activeDashboardId == 'ajustes'
                          ? (isDark ? SchoolTheme.electricBlue.withOpacity(0.12) : primaryColor.withOpacity(0.1))
                          : Colors.transparent,
                      border: _activeDashboardId == 'ajustes' && isDark ? Border.all(color: SchoolTheme.borderHighlight) : null,
                    ),
                    child: ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      leading: Icon(
                        Icons.settings_rounded,
                        color: _activeDashboardId == 'ajustes'
                            ? (isDark ? SchoolTheme.electricCyan : primaryColor)
                            : (isDark ? SchoolTheme.textSecondary : Colors.black54),
                      ),
                      title: Text(
                        'Ajustes',
                        style: TextStyle(
                          color: _activeDashboardId == 'ajustes'
                              ? (isDark ? SchoolTheme.textPrimary : primaryColor)
                              : (isDark ? SchoolTheme.textSecondary : Colors.black87),
                          fontWeight: _activeDashboardId == 'ajustes' ? FontWeight.bold : FontWeight.w500,
                          fontSize: 14,
                        ),
                      ),
                      onTap: () {
                        setState(() {
                          _activeDashboardId = 'ajustes';
                          _activeDashboardLabel = 'Ajustes';
                        });
                        Navigator.pop(context); // Close drawer
                        _loadActiveDashboardData();
                      },
                    ),
                  ),
                ],
              ),
            ),
            
            const Divider(color: SchoolTheme.borderSubtle, height: 1),
            SafeArea(
              top: false,
              bottom: true,
              child: Padding(
                padding: EdgeInsets.only(
                  left: 12,
                  right: 12,
                  top: 4,
                  bottom: SchoolTheme.safeBottomPadding(context, extra: 4),
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: const Icon(Icons.exit_to_app_rounded, color: SchoolTheme.danger),
                  title: const Text('Cerrar sesión', style: TextStyle(color: SchoolTheme.danger, fontWeight: FontWeight.bold, fontSize: 14)),
                  onTap: () {
                    auth.logout();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: RefreshIndicator(
          onRefresh: _loadActiveDashboardData,
          child: _isDataLoading
            ? _buildLoadingIndicator(context, primaryColor, 'Cargando $_activeDashboardLabel...')
            : _dataError != null
                ? Center(
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(32.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 64,
                            color: Theme.of(context).brightness == Brightness.dark ? Colors.white38 : Colors.black38,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Error: Exception: $_dataError',
                            style: TextStyle(
                              color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black87,
                              fontSize: 15,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : _buildActiveDashboardView(primaryColor, secondaryColor),
        ),
      ),
    );
  }

  Widget _buildActiveDashboardView(Color primary, Color secondary) {
    if (_activeDashboardId == 'ajustes') {
      return _buildSettingsView(primary, secondary);
    }

    if (_fetchedData.isEmpty && _activeDashboardId != 'panol' && _activeDashboardId != 'biblioteca' && _activeDashboardId != 'ofalumnos' && _activeDashboardId != 'oficina_alumnos' && _activeDashboardId != 'secretaria' && _activeDashboardId != 'preceptor' && _activeDashboardId != 'alumno' && _activeDashboardId != 'profesor' && _activeDashboardId != 'perfil' && _activeDashboardId != 'mis_notas') {
      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.inbox_rounded,
                size: 54,
                color: Theme.of(context).brightness == Brightness.dark ? Colors.white24 : Colors.black26,
              ),
              const SizedBox(height: 12),
              Text(
                'No hay datos para mostrar en este panel.',
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark ? Colors.white54 : Colors.black54,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Render corresponding panel views
    switch (_activeDashboardId) {
      case 'admin':
      case 'superadmin':
        return _buildAdminList();
      case 'ofalumnos':
      case 'oficina_alumnos':
        return const OficinaAlumnosView();
      case 'secretaria':
        return const SecretariaView();
      case 'panol':
        return _buildPanolList(secondary);
      case 'alumno':
        return _buildAlumnoTaskList(secondary);
      case 'mis_notas':
        return const MisNotasView();
      case 'profesor':
        return _buildProfesorSubjectsList();
      case 'preceptor':
        return _buildPreceptorCoursesList(primary, secondary);
      case 'biblioteca':
        return _buildBibliotecaList(secondary);
      case 'perfil':
        return _buildProfileDashboardView(primary, secondary);
      default:
        return Center(
          child: Text('Panel: $_activeDashboardLabel'),
        );
    }
  }

  // Profile Dashboard Layout (Panel Independiente de Mi Perfil)
  Widget _buildProfileDashboardView(Color primary, Color secondary) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: 20.0,
        right: 20.0,
        top: 20.0,
        bottom: SchoolTheme.safeBottomPadding(context, extra: 36),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(20.0),
            decoration: SchoolTheme.cardDecoration(isDark: isDark),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: SchoolTheme.electricBlue.withOpacity(0.5), width: 2),
                  ),
                  child: CircleAvatar(
                    radius: 34,
                    backgroundColor: isDark ? SchoolTheme.surfaceSubtle : primary.withOpacity(0.12),
                    child: Text(
                      user?.name != null && user!.name.isNotEmpty ? user.name[0].toUpperCase() : 'U',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: isDark ? SchoolTheme.electricCyan : primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? 'Usuario',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: SchoolTheme.electricBlue.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: SchoolTheme.electricBlue.withOpacity(0.35)),
                        ),
                        child: Text(
                          (user?.roleName ?? 'Rol Desconocido').toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: SchoolTheme.electricCyan,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        user?.email ?? '',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                        ),
                      ),
                      if (user?.dni != null && (user?.dni?.isNotEmpty ?? false)) ...[
                        const SizedBox(height: 2),
                        Text(
                          'DNI: ${user!.dni}',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section 1: Editar Datos Personales
          Text(
            'Datos Personales',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? SchoolTheme.textPrimary : Colors.black87,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(18.0),
            decoration: SchoolTheme.cardDecoration(isDark: isDark),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: SchoolTheme.electricBlue.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.person_rounded, color: SchoolTheme.electricCyan, size: 22),
                  ),
                  title: Text(
                    'Información General',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                    ),
                  ),
                  subtitle: Text(
                    'Modifica tu nombre, DNI, dirección o fecha de nacimiento',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                    ),
                  ),
                ),
                Divider(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade200),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: () => _showCompleteProfileDialog(context, auth),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Editar Información de Perfil', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                    elevation: 0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section 2: Seguridad & Cambiar Contraseña
          Text(
            'Seguridad - Cambiar Contraseña',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? SchoolTheme.textPrimary : Colors.black87,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(18.0),
            decoration: SchoolTheme.cardDecoration(isDark: isDark),
            child: Form(
              key: _changePasswordFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _currentPasswordController,
                    obscureText: true,
                    decoration: SchoolTheme.inputDecoration(
                      labelText: 'Contraseña Actual',
                      prefixIcon: Icons.lock_outline_rounded,
                      isDark: isDark,
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) return 'Ingresa tu contraseña actual';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _newPasswordController,
                    obscureText: true,
                    decoration: SchoolTheme.inputDecoration(
                      labelText: 'Nueva Contraseña',
                      prefixIcon: Icons.lock_reset_rounded,
                      isDark: isDark,
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) return 'Ingresa una nueva contraseña';
                      if (value.length < 6) return 'Debe tener al menos 6 caracteres';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: true,
                    decoration: SchoolTheme.inputDecoration(
                      labelText: 'Confirmar Nueva Contraseña',
                      prefixIcon: Icons.check_circle_outline_rounded,
                      isDark: isDark,
                    ),
                    validator: (value) {
                      if (value != _newPasswordController.text) return 'Las contraseñas no coinciden';
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => _submitChangePassword(primary),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                      elevation: 0,
                    ),
                    child: const Text('Actualizar Contraseña', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Settings Panel Layout (Configuración / Preferencias solamente)
  Widget _buildSettingsView(Color primary, Color secondary) {
    final auth = Provider.of<AuthProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: 20.0,
        right: 20.0,
        top: 20.0,
        bottom: SchoolTheme.safeBottomPadding(context, extra: 36),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (auth.currentUser?.roleName == 'superadmin' || auth.currentUser?.email == 'alejogarcia.dev@gmail.com') ...[
            Text(
              'Gestión de Colegio Activo (Superadmin)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isDark ? SchoolTheme.textPrimary : Colors.black87,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(18.0),
              decoration: SchoolTheme.cardDecoration(isDark: isDark),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Colegio Seleccionado Actualmente:',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    auth.currentSchool?.name ?? 'Ninguno',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    dropdownColor: isDark ? SchoolTheme.surfaceElevated : Colors.white,
                    decoration: SchoolTheme.inputDecoration(
                      labelText: 'Cambiar a otro colegio',
                      isDark: isDark,
                    ),
                    value: _allSchools.any((s) => s['id'].toString() == auth.currentSchool?.id.toString())
                        ? auth.currentSchool?.id.toString()
                        : null,
                    items: _allSchools.map((s) {
                      return DropdownMenuItem<String>(
                        value: s['id'].toString(),
                        child: Text(
                          s['name'] ?? '',
                          style: TextStyle(color: isDark ? SchoolTheme.textPrimary : Colors.black87),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) async {
                      if (val != null) {
                        final selectedMap = _allSchools.firstWhere((s) => s['id'].toString() == val);
                        final schoolObj = School.fromJson(selectedMap as Map<String, dynamic>);
                        
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Cambiando de colegio...'), duration: Duration(seconds: 1)),
                        );
                        
                        await auth.changeSchool(schoolObj);
                        _loadActiveDashboardData();
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
          // Section Preferences
          Text(
            'Preferencias',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? SchoolTheme.textPrimary : Colors.black87,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: SchoolTheme.cardDecoration(isDark: isDark),
            child: Column(
              children: [
                SwitchListTile(
                  activeColor: SchoolTheme.electricCyan,
                  title: Text(
                    'Notificaciones Push',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                    ),
                  ),
                  subtitle: Text(
                    'Recibir avisos de nuevas tareas y préstamos',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                    ),
                  ),
                  value: _pushNotificationsEnabled,
                  onChanged: (val) {
                    setState(() {
                      _pushNotificationsEnabled = val;
                    });
                  },
                ),
                Divider(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade200, height: 1),
                ListTile(
                  title: Text(
                    'Tema de la aplicación',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                    ),
                  ),
                  subtitle: Text(
                    'Elegir la apariencia visual del sistema',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                    ),
                  ),
                  trailing: DropdownButton<String>(
                    value: auth.themeSetting,
                    dropdownColor: isDark ? SchoolTheme.surfaceElevated : Colors.white,
                    style: TextStyle(color: isDark ? SchoolTheme.textPrimary : Colors.black87),
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(
                        value: 'system',
                        child: Text('Por sistema'),
                      ),
                      DropdownMenuItem(
                        value: 'light',
                        child: Text('Claro'),
                      ),
                      DropdownMenuItem(
                        value: 'dark',
                        child: Text('Oscuro'),
                      ),
                    ],
                    onChanged: (String? val) {
                      if (val != null) {
                        auth.setThemeSetting(val);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Diálogo para crear un alumno en la Oficina de Alumnos
  void _showCreateStudentDialog(String apiUrl, String token) {
    showDialog(
      context: context,
      builder: (context) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final primaryColor = auth.getPrimaryColor();
        return AlertDialog(
          title: const Text('Registrar Nuevo Alumno'),
          content: Form(
            key: _newStudentFormKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _studentDniController,
                    decoration: const InputDecoration(labelText: 'DNI'),
                    keyboardType: TextInputType.number,
                    validator: (v) => v == null || v.isEmpty ? 'Campo requerido' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _studentNameController,
                    decoration: const InputDecoration(labelText: 'Nombre'),
                    validator: (v) => v == null || v.isEmpty ? 'Campo requerido' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _studentLastNameController,
                    decoration: const InputDecoration(labelText: 'Apellido'),
                    validator: (v) => v == null || v.isEmpty ? 'Campo requerido' : null,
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
              onPressed: () async {
                if (!_newStudentFormKey.currentState!.validate()) return;
                try {
                  await ApiClient.postSchoolData(
                    apiUrl,
                    '/alumnos/',
                    {
                      'dni': _studentDniController.text.trim(),
                      'nombre': _studentNameController.text.trim(),
                      'apellido': _studentLastNameController.text.trim(),
                      'folio': null,
                      'legajo': null,
                      'historial': [],
                    },
                    token,
                  );
                  Navigator.pop(context);
                  _studentDniController.clear();
                  _studentNameController.clear();
                  _studentLastNameController.clear();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Alumno registrado con éxito')),
                  );
                  _loadActiveDashboardData();
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                  );
                }
              },
              child: const Text('Registrar'),
            ),
          ],
        );
      },
    );
  }

  // Diálogo para crear una Tarea (Profesor)
  void _showCreateTaskDialog(String apiUrl, String token) {
    int? selectedMateriaId;
    DateTime? selectedDate;
    TimeOfDay? selectedTime;
    int? attachedFileId;
    String? attachedFileName;
    bool isFileUploading = false;

    // Load teacher materias
    final teacherMaterias = _fetchedData;
    if (teacherMaterias.isNotEmpty) {
      selectedMateriaId = teacherMaterias.first['id'] as int?;
    }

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
                    children: [
                      DropdownButtonFormField<int>(
                        value: selectedMateriaId,
                        decoration: const InputDecoration(labelText: 'Materia', border: OutlineInputBorder()),
                        items: teacherMaterias.map<DropdownMenuItem<int>>((m) {
                          return DropdownMenuItem<int>(
                            value: m['id'] as int?,
                            child: Text(m['nombre'] ?? 'Materia', overflow: TextOverflow.ellipsis),
                          );
                        }).toList(),
                        onChanged: (val) => setStateDialog(() => selectedMateriaId = val),
                        validator: (v) => v == null ? 'Selecciona una materia' : null,
                      ),
                      const SizedBox(height: 12),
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
                          helperText: 'Usa guiones "-" para agregar items.',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 3,
                        validator: (v) => v == null || v.isEmpty ? 'Campo requerido' : null,
                      ),
                      const SizedBox(height: 12),
                      // Due date selection
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.calendar_month),
                              label: Text(selectedDate == null 
                                  ? 'Fecha Límite' 
                                  : '${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}'),
                              onPressed: () async {
                                final now = DateTime.now();
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: now.add(const Duration(days: 1)),
                                  firstDate: now,
                                  lastDate: now.add(const Duration(days: 365)),
                                );
                                if (picked != null) {
                                  setStateDialog(() => selectedDate = picked);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.access_time),
                              label: Text(selectedTime == null 
                                  ? 'Hora Límite' 
                                  : selectedTime!.format(context)),
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: const TimeOfDay(hour: 23, minute: 59),
                                );
                                if (picked != null) {
                                  setStateDialog(() => selectedTime = picked);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Attachment selection
                      if (isFileUploading)
                        const CircularProgressIndicator()
                      else if (attachedFileId != null)
                        Row(
                          children: [
                            const Icon(Icons.attach_file, color: Colors.green),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(attachedFileName ?? 'Adjunto', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: Colors.red),
                              onPressed: () => setStateDialog(() {
                                attachedFileId = null;
                                attachedFileName = null;
                              }),
                            ),
                          ],
                        )
                      else
                        OutlinedButton.icon(
                          icon: const Icon(Icons.upload_file),
                          label: const Text('Adjuntar Archivo'),
                          onPressed: () async {
                            try {
                              final result = await FilePicker.platform.pickFiles();
                              if (result == null || result.files.single.path == null) return;
                              setStateDialog(() => isFileUploading = true);
                              final filePath = result.files.single.path!;
                              final name = result.files.single.name;

                              final request = http.MultipartRequest('POST', Uri.parse('$apiUrl/archivos/upload'));
                              request.headers['Authorization'] = 'Bearer $token';
                              request.files.add(await http.MultipartFile.fromPath('file', filePath));
                              final response = await request.send();

                              if (response.statusCode == 200 || response.statusCode == 201) {
                                final resStr = await response.stream.bytesToString();
                                final Map<String, dynamic> resData = json.decode(resStr);
                                setStateDialog(() {
                                  attachedFileId = resData['id'];
                                  attachedFileName = name;
                                  isFileUploading = false;
                                });
                              } else {
                                throw Exception('Error ${response.statusCode}');
                              }
                            } catch (e) {
                              setStateDialog(() => isFileUploading = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                              );
                            }
                          },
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
                  onPressed: isFileUploading ? null : () async {
                    if (!_newTaskFormKey.currentState!.validate()) return;
                    try {
                      String? limitStr;
                      if (selectedDate != null) {
                        final hr = selectedTime?.hour ?? 23;
                        final min = selectedTime?.minute ?? 59;
                        limitStr = DateTime(
                          selectedDate!.year,
                          selectedDate!.month,
                          selectedDate!.day,
                          hr,
                          min,
                        ).toIso8601String();
                      }

                      await ApiClient.postSchoolData(
                        apiUrl,
                        '/campus/tareas/',
                        {
                          'materia_id': selectedMateriaId,
                          'titulo': _taskTitleController.text.trim(),
                          'descripcion': _taskDescController.text.trim(),
                          if (limitStr != null) 'fecha_limite': limitStr,
                          if (attachedFileId != null) 'archivo_id': attachedFileId,
                        },
                        token,
                      );
                      Navigator.pop(context);
                      _taskTitleController.clear();
                      _taskDescController.clear();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Tarea creada con éxito')),
                      );
                      _loadActiveDashboardData();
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

  // Diálogo para pedir herramientas al pañol (Profesor) con multi-selección y carrito
  void _showRequestToolDialog(String apiUrl, String token) {
    List<Map<String, dynamic>> cart = [];
    String dialogSearchQuery = '';
    List<dynamic> localTools = List.from(_panolTools);
    bool isLoadingToolsLocally = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final primaryColor = auth.getPrimaryColor();
        final secondaryColor = auth.getSecondaryColor();
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final theme = Theme.of(context);

        return StatefulBuilder(
          builder: (context, setStateModal) {
            // Cargar herramientas en caso de que no estuvieran cargadas
            if (localTools.isEmpty && !isLoadingToolsLocally) {
              isLoadingToolsLocally = true;
              ApiClient.getSchoolData(apiUrl, '/categories/tools', token).then((data) {
                setStateModal(() {
                  localTools = data;
                  isLoadingToolsLocally = false;
                });
              }).catchError((err) {
                setStateModal(() {
                  isLoadingToolsLocally = false;
                });
              });
            }

            final filteredTools = localTools.where((t) {
              final name = (t['name'] ?? '').toString().toLowerCase();
              final cat = (t['category_name'] ?? '').toString().toLowerCase();
              final typeName = (t['type_name'] ?? '').toString().toLowerCase();
              final q = dialogSearchQuery.toLowerCase();
              return name.contains(q) || cat.contains(q) || typeName.contains(q);
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Nuevo Pedido al Pañol',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),

                  // Buscador
                  Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Buscar herramienta por nombre o categoría...',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onChanged: (val) {
                        setStateModal(() {
                          dialogSearchQuery = val;
                        });
                      },
                    ),
                  ),

                  // Listado de herramientas disponibles (Mitad superior)
                  Expanded(
                    flex: 4,
                    child: isLoadingToolsLocally
                        ? const Center(child: CircularProgressIndicator())
                        : filteredTools.isEmpty
                            ? const Center(child: Text('No se encontraron herramientas.'))
                            : ListView.builder(
                                itemCount: filteredTools.length,
                                itemBuilder: (context, idx) {
                                  final tool = filteredTools[idx];
                                  final toolId = tool['id'];
                                  final name = tool['name'] ?? 'Herramienta';
                                  final stock = tool['stock'] ?? 0;
                                  final cat = tool['category_name'] ?? 'General';
                                  final type = tool['type_name'] ?? '';

                                  final cartIndex = cart.indexWhere((item) => item['tool_id'] == toolId);
                                  final cartQty = cartIndex != -1 ? cart[cartIndex]['quantity'] : 0;

                                  return ListTile(
                                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    subtitle: Text('$cat > $type | Disponible: $stock'),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (cartQty > 0) ...[
                                          IconButton(
                                            icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent),
                                            onPressed: () {
                                              setStateModal(() {
                                                if (cart[cartIndex]['quantity'] > 1) {
                                                  cart[cartIndex]['quantity']--;
                                                } else {
                                                  cart.removeAt(cartIndex);
                                                }
                                              });
                                            },
                                          ),
                                          Text('$cartQty', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                        ],
                                        IconButton(
                                          icon: const Icon(Icons.add_circle_outline, color: Colors.green),
                                          onPressed: () {
                                            if (stock <= cartQty) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('No hay suficiente stock en el pañol')),
                                              );
                                              return;
                                            }
                                            setStateModal(() {
                                              if (cartIndex != -1) {
                                                cart[cartIndex]['quantity']++;
                                              } else {
                                                cart.add({
                                                  'tool_id': toolId,
                                                  'tool_name': name,
                                                  'quantity': 1,
                                                });
                                              }
                                            });
                                          },
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),

                  const Divider(height: 1),

                  // Resumen de Carrito (Mitad inferior)
                  Container(
                    padding: const EdgeInsets.all(12),
                    color: isDark ? Colors.black12 : Colors.grey.withOpacity(0.05),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Items seleccionados: ${cart.fold(0, (sum, item) => sum + (item['quantity'] as int))}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Total herramientas: ${cart.length}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),

                  // Botón para enviar pedido
                  SafeArea(
                    top: false,
                    bottom: true,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        16.0,
                        12.0,
                        16.0,
                        36.0 + MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 4,
                          ),
                          onPressed: cart.isEmpty
                              ? null
                              : () async {
                                  Navigator.pop(context); // Cerrar bottom sheet
                                  try {
                                    // Transformar al formato que espera el backend
                                    final orderItems = cart.map((item) => {
                                      'tool_id': item['tool_id'],
                                      'category_id': null,
                                      'quantity': item['quantity'],
                                    }).toList();

                                    await ApiClient.postSchoolData(
                                      apiUrl,
                                      '/orders',
                                      {'items': orderItems},
                                      token,
                                    );

                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Row(
                                            children: [
                                              Icon(Icons.check_circle, color: Colors.white),
                                              SizedBox(width: 10),
                                              Text(
                                                'Pedido hecho',
                                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                                              ),
                                            ],
                                          ),
                                          backgroundColor: Colors.green,
                                          duration: Duration(seconds: 4),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                    _loadActiveDashboardData();
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Error al enviar pedido: $e'), backgroundColor: Colors.redAccent),
                                      );
                                    }
                                  }
                                },
                          child: const Text('Enviar Pedido al Pañolero', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        ),
                      ),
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

  // Panel Admin: List of users in the system
  Widget _buildAdminList() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final primaryColor = auth.getPrimaryColor();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            child: TabBar(
              labelColor: isDark ? SchoolTheme.electricCyan : primaryColor,
              unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
              indicatorColor: isDark ? SchoolTheme.electricBlue : primaryColor,
              indicatorWeight: 3,
              tabs: const [
                Tab(icon: Icon(Icons.badge_rounded), text: 'Personal'),
                Tab(icon: Icon(Icons.class_rounded), text: 'Cursos'),
                Tab(icon: Icon(Icons.campaign_rounded), text: 'Notificaciones'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildAdminUsersTab(),
                _buildAdminCursosTab(),
                _buildAdminNotificationsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminUsersTab() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final primaryColor = auth.getPrimaryColor();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    String getRoleLabel(String name) {
      switch (name.toLowerCase()) {
        case 'superadmin':
          return 'Super Admin';
        case 'admin':
          return 'Administradores';
        case 'profesor':
          return 'Docentes';
        case 'secretaria':
        case 'secretario':
          return 'Secretaría';
        case 'preceptor':
          return 'Preceptores';
        case 'bibliotecario':
          return 'Bibliotecarios';
        case 'oficina_alumnos':
          return 'Of. Alumnos';
        case 'panol':
          return 'Pañoleros';
        default:
          return name.isNotEmpty ? (name[0].toUpperCase() + name.substring(1)) : name;
      }
    }

    // Excluir alumnos: el panel de administración gestiona únicamente personal del colegio
    final staffUsers = _fetchedData.where((u) {
      final roleId = u['role_id'] as int?;
      final roleName = (u['role_name'] ?? '').toString().toLowerCase();
      if (roleId == 5 || roleName == 'alumno') return false;
      return true;
    }).toList();

    final filteredUsers = staffUsers.where((u) {
      if (_selectedFilterRoleId == 0) return true;
      final roleId = u['role_id'] as int?;
      return roleId == _selectedFilterRoleId;
    }).toList();

    final staffRoles = _adminRoles.where((role) {
      final roleId = role['id'] as int?;
      final roleName = (role['name'] as String? ?? '').toLowerCase();
      return roleId != 5 && roleName != 'alumno';
    }).toList();

    return Column(
      children: [
        Container(
          height: 52,
          color: isDark ? SchoolTheme.surfaceDark : Colors.white,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(
                    'Todo el Personal (${staffUsers.length})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: _selectedFilterRoleId == 0 ? FontWeight.bold : FontWeight.normal,
                      color: _selectedFilterRoleId == 0 ? Colors.white : (isDark ? SchoolTheme.textSecondary : Colors.black87),
                    ),
                  ),
                  selected: _selectedFilterRoleId == 0,
                  selectedColor: isDark ? SchoolTheme.electricBlue : primaryColor,
                  backgroundColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.withOpacity(0.15),
                  shape: RoundedRectangleBorder(borderRadius: SchoolTheme.chipRadius),
                  side: BorderSide(
                    color: _selectedFilterRoleId == 0 ? SchoolTheme.electricBlue : (isDark ? SchoolTheme.borderSubtle : Colors.transparent),
                  ),
                  onSelected: (val) {
                    if (val) {
                      setState(() {
                        _selectedFilterRoleId = 0;
                      });
                    }
                  },
                ),
              ),
              ...staffRoles.map((role) {
                final roleId = role['id'] as int;
                final roleName = role['name'] as String? ?? '';
                final isSelected = _selectedFilterRoleId == roleId;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(
                      getRoleLabel(roleName),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        color: isSelected ? Colors.white : (isDark ? SchoolTheme.textSecondary : Colors.black87),
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: isDark ? SchoolTheme.electricBlue : primaryColor,
                    backgroundColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.withOpacity(0.15),
                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.chipRadius),
                    side: BorderSide(
                      color: isSelected ? SchoolTheme.electricBlue : (isDark ? SchoolTheme.borderSubtle : Colors.transparent),
                    ),
                    onSelected: (val) {
                      if (val) {
                        setState(() {
                          _selectedFilterRoleId = roleId;
                        });
                      }
                    },
                  ),
                );
              }).toList(),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isSmall = constraints.maxWidth < 380;
              final titleSection = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Personal Institucional',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Docentes, preceptores, secretaría y administración',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                    ),
                  ),
                ],
              );
              final actionButton = ElevatedButton.icon(
                icon: const Icon(Icons.person_add_rounded, size: 18),
                label: const Text('Alta Personal', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark ? SchoolTheme.electricBlue : primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                  elevation: 2,
                ),
                onPressed: () {
                  _showCreateUserDialog(primaryColor);
                },
              );

              if (isSmall) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    titleSection,
                    const SizedBox(height: 10),
                    actionButton,
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: titleSection),
                  const SizedBox(width: 8),
                  actionButton,
                ],
              );
            },
          ),
        ),
        Expanded(
          child: filteredUsers.isEmpty
              ? Center(
                  child: Text(
                    'No hay miembros del personal en este rol.',
                    style: TextStyle(color: isDark ? SchoolTheme.textSecondary : Colors.black54),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, SchoolTheme.safeBottomPadding(context, extra: 32)),
                  itemCount: filteredUsers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = filteredUsers[index];
                    final name = item['name'] ?? 'Usuario';
                    final email = item['email'] ?? 'Sin email';
                    final rawDni = item['dni'] ?? (item['alumno_profile'] != null ? item['alumno_profile']['dni'] : null);
                    final dni = (rawDni != null && rawDni.toString().trim().isNotEmpty) ? rawDni.toString().trim() : 'Sin DNI';
                    final dashboards = (item['dashboards'] as List<dynamic>?)?.join(', ') ?? 'Ninguno';

                    return Card(
                      color: isDark ? SchoolTheme.surfaceDark : Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: SchoolTheme.cardRadius,
                        side: BorderSide(color: isDark ? SchoolTheme.borderSubtle : Colors.black12, width: 1),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        leading: CircleAvatar(
                          backgroundColor: isDark ? SchoolTheme.electricBlue.withOpacity(0.15) : Colors.blueGrey.shade100,
                          child: Icon(
                            Icons.person_rounded,
                            color: isDark ? SchoolTheme.electricCyan : primaryColor,
                          ),
                        ),
                        title: Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            '$email | DNI: $dni\nPaneles: $dashboards',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                              height: 1.3,
                            ),
                          ),
                        ),
                        isThreeLine: true,
                        trailing: IconButton(
                          icon: Icon(
                            Icons.edit_rounded,
                            color: isDark ? SchoolTheme.electricCyan : primaryColor,
                          ),
                          onPressed: () {
                            _showEditUserDialog(primaryColor, item);
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAdminCursosTab() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final primaryColor = auth.getPrimaryColor();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    final years = ['1er Año', '2do Año', '3er Año', '4to Año', '5to Año', '6to Año', '7mo Año', 'Otros'];
    
    String getCursoAnio(dynamic c) {
      final anioRaw = c['anio']?.toString() ?? '';
      String anio = anioRaw.trim().toLowerCase();
      if (anio.isEmpty) {
        final name = c['nombre']?.toString().toLowerCase() ?? '';
        if (name.startsWith('1')) return '1er Año';
        if (name.startsWith('2')) return '2do Año';
        if (name.startsWith('3')) return '3er Año';
        if (name.startsWith('4')) return '4to Año';
        if (name.startsWith('5')) return '5to Año';
        if (name.startsWith('6')) return '6to Año';
        if (name.startsWith('7')) return '7mo Año';
        return 'Otros';
      }
      
      if (anio == '1' || anio.contains('1er') || anio.contains('1ro') || anio.startsWith('1')) return '1er Año';
      if (anio == '2' || anio.contains('2do') || anio.startsWith('2')) return '2do Año';
      if (anio == '3' || anio.contains('3er') || anio.contains('3ro') || anio.startsWith('3')) return '3er Año';
      if (anio == '4' || anio.contains('4to') || anio.startsWith('4')) return '4to Año';
      if (anio == '5' || anio.contains('5to') || anio.startsWith('5')) return '5to Año';
      if (anio == '6' || anio.contains('6to') || anio.startsWith('6')) return '6to Año';
      if (anio == '7' || anio.contains('7mo') || anio.startsWith('7')) return '7mo Año';
      
      return 'Otros';
    }
    
    return Column(
      children: [
        Container(
          color: isDark ? SchoolTheme.surfaceDark : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Crear Curso', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? SchoolTheme.electricBlue : primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                    elevation: 2,
                  ),
                  onPressed: () => _showCreateCursoDialogAdmin(primaryColor),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.menu_book_rounded, size: 16),
                  label: const Text('Crear Materia', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark ? SchoolTheme.electricCyan : primaryColor,
                    side: BorderSide(color: isDark ? SchoolTheme.electricBlue : primaryColor),
                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                  ),
                  onPressed: () => _showCreateMateriaDialogAdmin(primaryColor),
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: isDark ? SchoolTheme.borderSubtle : Colors.black12),
        Expanded(
          child: _adminCourses.isEmpty
              ? Center(
                  child: Text(
                    'No hay cursos creados.',
                    style: TextStyle(color: isDark ? SchoolTheme.textSecondary : Colors.black54),
                  ),
                )
              : ListView(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, SchoolTheme.safeBottomPadding(context, extra: 32)),
                  children: years.map((yr) {
                    final yrCourses = _adminCourses.where((c) => getCursoAnio(c) == yr).toList();
                    if (yrCourses.isEmpty) return const SizedBox.shrink();
                    
                    return Card(
                      color: isDark ? SchoolTheme.surfaceDark : Colors.white,
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: SchoolTheme.cardRadius,
                        side: BorderSide(color: isDark ? SchoolTheme.borderSubtle : Colors.black12, width: 1),
                      ),
                      child: ExpansionTile(
                        leading: CircleAvatar(
                          backgroundColor: isDark ? SchoolTheme.electricBlue.withOpacity(0.15) : Colors.blueGrey.shade100,
                          child: Icon(Icons.school_rounded, color: isDark ? SchoolTheme.electricCyan : primaryColor),
                        ),
                        title: Text(yr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        subtitle: Text(
                          '${yrCourses.length} división(es)',
                          style: TextStyle(color: isDark ? SchoolTheme.textSecondary : Colors.black54),
                        ),
                        children: yrCourses.map((c) {
                          return ListTile(
                            title: Text(c['nombre'] ?? 'Sin Nombre', style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(
                              'Turno: ${c['turno'] ?? ''} | Preceptor: ${c['preceptor_principal_name'] ?? 'Sin asignar'}',
                              style: TextStyle(fontSize: 12, color: isDark ? SchoolTheme.textSecondary : Colors.black54),
                            ),
                            trailing: Icon(Icons.settings_rounded, color: isDark ? SchoolTheme.electricCyan : primaryColor),
                            onTap: () => _showConfigureCursoDialog(c),
                          );
                        }).toList(),
                      ),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }

  void _showConfigureCursoDialog(dynamic course) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final primaryColor = auth.getPrimaryColor();
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    
    final preceptors = _fetchedData.where((u) {
      final dashboards = u['dashboards'] as List<dynamic>? ?? [];
      return dashboards.contains('preceptor');
    }).toList();
    
    int? selectedPreceptorId = course['preceptor_principal_id'];
    final courseMaterias = _adminSubjects.where((m) => m['curso'] == course['nombre']).toList();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text('Configurar ${course['nombre']}'),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Preceptor Asignado', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<int>(
                        value: selectedPreceptorId == 0 ? null : selectedPreceptorId,
                        decoration: const InputDecoration(border: OutlineInputBorder()),
                        items: [
                          const DropdownMenuItem<int>(
                            value: null,
                            child: Text('Sin asignar'),
                          ),
                          ...preceptors.map((p) => DropdownMenuItem<int>(
                            value: p['id'] as int,
                            child: Text(p['name'] ?? 'Preceptor'),
                          )),
                        ],
                        onChanged: (val) async {
                          setStateDialog(() {
                            selectedPreceptorId = val;
                          });
                          try {
                            await ApiClient.putSchoolData(
                              apiUrl,
                              '/cursos/${course['id']}',
                              {'preceptor_principal_id': val ?? 0},
                              token,
                            );
                            _loadActiveDashboardData();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Preceptor actualizado con éxito')),
                            );
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Materias del Curso', style: TextStyle(fontWeight: FontWeight.bold)),
                          TextButton.icon(
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Agregar Materia', style: TextStyle(fontSize: 12)),
                            onPressed: () {
                              Navigator.pop(context);
                              _showCreateMateriaDialogForCurso(course['nombre']);
                            },
                          ),
                        ],
                      ),
                      const Divider(),
                      if (courseMaterias.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.0),
                          child: Text('No hay materias asociadas a este curso.', style: TextStyle(color: Colors.grey, fontSize: 13)),
                        )
                      else
                        ...courseMaterias.map((m) {
                          int? selectedTeacherId = m['profesor_id'];
                          
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6.0),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(m['nombre'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      Text(m['tipo'] == 'taller' ? 'Taller' : 'Aula', style: const TextStyle(color: Colors.grey, fontSize: 11)),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 3,
                                  child: DropdownButton<int>(
                                    value: selectedTeacherId == 0 ? null : selectedTeacherId,
                                    isExpanded: true,
                                    hint: const Text('Sin Docente', style: TextStyle(fontSize: 12)),
                                    underline: const SizedBox(),
                                    items: [
                                      const DropdownMenuItem<int>(
                                        value: null,
                                        child: Text('Sin Docente', style: TextStyle(fontSize: 12)),
                                      ),
                                      ..._adminTeachers.map((t) => DropdownMenuItem<int>(
                                        value: t['id'] as int,
                                        child: Text('${t['nombre']} ${t['apellido']}', style: const TextStyle(fontSize: 12)),
                                      )),
                                    ],
                                    onChanged: (val) async {
                                      try {
                                        await ApiClient.putSchoolData(
                                          apiUrl,
                                          '/materias/${m['id']}',
                                          {'profesor_id': val ?? 0},
                                          token,
                                        );
                                        setStateDialog(() {
                                          m['profesor_id'] = val;
                                        });
                                        _loadActiveDashboardData();
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Profesor de la materia actualizado')),
                                        );
                                      } catch (e) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                    ],
                  ),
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

  void _showCreateMateriaDialogForCurso(String cursoNombre) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final primaryColor = auth.getPrimaryColor();
    final nameCtrl = TextEditingController();
    final typeNotifier = ValueNotifier<String>('aula');
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Nueva Materia para $cursoNombre'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nombre de la Materia', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<String>(
                valueListenable: typeNotifier,
                builder: (context, val, _) {
                  return DropdownButtonFormField<String>(
                    value: val,
                    decoration: const InputDecoration(labelText: 'Tipo de Materia', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'aula', child: Text('Aula')),
                      DropdownMenuItem(value: 'taller', child: Text('Taller')),
                    ],
                    onChanged: (newVal) => typeNotifier.value = newVal ?? 'aula',
                  );
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                try {
                  await ApiClient.postSchoolData(
                    apiUrl,
                    '/materias/',
                    {
                      'nombre': nameCtrl.text.trim(),
                      'curso': cursoNombre,
                      'tipo': typeNotifier.value,
                    },
                    token,
                  );
                  Navigator.pop(context);
                  _loadActiveDashboardData();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Materia creada con éxito')),
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                  );
                }
              },
              child: const Text('Crear'),
            ),
          ],
        );
      },
    );
  }

  void _showCreateUserDialog(Color primaryColor) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final nameCtrl = TextEditingController();
    final apellidoCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final dniCtrl = TextEditingController();
    bool obscurePassword = true;
    bool isSubmitting = false;

    // Solo roles de personal institucional (excluir alumnos de forma estricta)
    final candidateRoles = _adminRoles.isNotEmpty
        ? _adminRoles.where((role) {
            final roleId = role['id'] as int?;
            final roleName = (role['name'] as String? ?? '').toLowerCase();
            return roleId != 5 && roleName != 'alumno';
          }).map((role) {
            final roleId = role['id'] as int;
            final roleName = role['name'] as String? ?? '';
            String label = roleName;
            IconData icon = Icons.badge_outlined;
            switch (roleName.toLowerCase()) {
              case 'superadmin':
                label = 'Super Admin';
                icon = Icons.admin_panel_settings_rounded;
                break;
              case 'admin':
                label = 'Administrador';
                icon = Icons.admin_panel_settings_rounded;
                break;
              case 'secretaria':
              case 'secretario':
                label = 'Secretaría';
                icon = Icons.assignment_ind_rounded;
                break;
              case 'preceptor':
                label = 'Preceptor';
                icon = Icons.supervisor_account_rounded;
                break;
              case 'profesor':
                label = 'Docente / Profesor';
                icon = Icons.school_rounded;
                break;
              case 'bibliotecario':
                label = 'Bibliotecario';
                icon = Icons.menu_book_rounded;
                break;
              case 'oficina_alumnos':
                label = 'Oficina de Alumnos';
                icon = Icons.groups_rounded;
                break;
              case 'panol':
                label = 'Pañolero';
                icon = Icons.inventory_2_rounded;
                break;
            }
            return {'id': roleId, 'label': label, 'icon': icon};
          }).toList()
        : [
            {'id': 1, 'label': 'Super Admin', 'icon': Icons.admin_panel_settings_rounded},
            {'id': 2, 'label': 'Administrador', 'icon': Icons.admin_panel_settings_rounded},
            {'id': 9, 'label': 'Secretaría', 'icon': Icons.assignment_ind_rounded},
            {'id': 8, 'label': 'Preceptor', 'icon': Icons.supervisor_account_rounded},
            {'id': 4, 'label': 'Docente / Profesor', 'icon': Icons.school_rounded},
            {'id': 3, 'label': 'Pañolero', 'icon': Icons.inventory_2_rounded},
            {'id': 6, 'label': 'Oficina de Alumnos', 'icon': Icons.groups_rounded},
            {'id': 7, 'label': 'Bibliotecario', 'icon': Icons.menu_book_rounded},
          ];

    int selectedRoleId = candidateRoles.any((r) => r['label'] == 'Docente / Profesor')
        ? candidateRoles.firstWhere((r) => r['label'] == 'Docente / Profesor')['id'] as int
        : (candidateRoles.isNotEmpty ? candidateRoles.first['id'] as int : 4);

    final availableDashboards = [
      {'id': 'profesor', 'label': 'Profesor', 'icon': Icons.school_rounded},
      {'id': 'preceptor', 'label': 'Preceptor', 'icon': Icons.supervisor_account_rounded},
      {'id': 'secretaria', 'label': 'Secretaría', 'icon': Icons.assignment_ind_rounded},
      {'id': 'ofalumnos', 'label': 'Of. Alumnos', 'icon': Icons.groups_rounded},
      {'id': 'panol', 'label': 'Pañolero', 'icon': Icons.inventory_2_rounded},
      {'id': 'biblioteca', 'label': 'Bibliotecario', 'icon': Icons.menu_book_rounded},
      {'id': 'admin', 'label': 'Administrador', 'icon': Icons.admin_panel_settings_rounded},
    ];
    final selectedDashboards = <String>[];
    String selectedTeacherType = 'aula';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            final selectedRole = candidateRoles.firstWhere(
              (r) => r['id'] == selectedRoleId,
              orElse: () => {'id': 0, 'label': '', 'icon': Icons.badge_outlined},
            );
            final roleLabelLower = selectedRole['label'].toString().toLowerCase();
            final isTeacher = roleLabelLower.contains('docente') ||
                roleLabelLower.contains('profesor') ||
                selectedDashboards.contains('profesor');

            return AlertDialog(
              backgroundColor: isDark ? SchoolTheme.surfaceDark : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: SchoolTheme.dialogRadius),
              actionsOverflowButtonSpacing: 8,
              titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (isDark ? SchoolTheme.electricBlue : primaryColor).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.person_add_rounded,
                      color: isDark ? SchoolTheme.electricCyan : primaryColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Alta de Personal',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                          ),
                        ),
                        Text(
                          'Docentes, preceptores, secretaría y administración',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.75,
                  maxWidth: 500,
                ),
                child: SizedBox(
                  width: MediaQuery.of(context).size.width * 0.9,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                      // Nombre y Apellido
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: nameCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: 'Nombre *',
                                prefixIcon: const Icon(Icons.person_outline, size: 20),
                                filled: true,
                                fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: apellidoCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: 'Apellido *',
                                prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                                filled: true,
                                fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // DNI
                      TextField(
                        controller: dniCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'DNI (Opcional)',
                          hintText: 'Sin puntos ni espacios (opcional)',
                          prefixIcon: const Icon(Icons.pin_outlined, size: 20),
                          filled: true,
                          fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          isDense: true,
                        ),
                        onChanged: (val) {
                          if (passCtrl.text.isEmpty && val.trim().isNotEmpty) {
                            setStateModal(() {
                              passCtrl.text = 'Personal${val.trim()}!';
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),

                      // Correo Electrónico
                      TextField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Correo Electrónico (Gmail) *',
                          hintText: 'ejemplo@gmail.com',
                          prefixIcon: const Icon(Icons.email_outlined, size: 20),
                          filled: true,
                          fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Contraseña inicial
                      TextField(
                        controller: passCtrl,
                        obscureText: obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Contraseña Inicial *',
                          prefixIcon: const Icon(Icons.lock_outline, size: 20),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscurePassword ? Icons.visibility_off : Icons.visibility,
                              size: 20,
                              color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                            ),
                            onPressed: () {
                              setStateModal(() {
                                obscurePassword = !obscurePassword;
                              });
                            },
                          ),
                          filled: true,
                          fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          isDense: true,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          icon: const Icon(Icons.auto_awesome, size: 14),
                          label: const Text('Generar contraseña temporal', style: TextStyle(fontSize: 11)),
                          onPressed: () {
                            final dniVal = dniCtrl.text.trim();
                            setStateModal(() {
                              passCtrl.text = dniVal.isNotEmpty ? 'Personal$dniVal!' : 'Personal2026!';
                              obscurePassword = false;
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Rol Principal
                      DropdownButtonFormField<int>(
                        value: selectedRoleId,
                        decoration: InputDecoration(
                          labelText: 'Rol Principal Institucional *',
                          prefixIcon: const Icon(Icons.security_rounded, size: 20),
                          filled: true,
                          fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          isDense: true,
                        ),
                        items: candidateRoles.map((role) {
                          return DropdownMenuItem<int>(
                            value: role['id'] as int,
                            child: Row(
                              children: [
                                Icon(role['icon'] as IconData, size: 18, color: isDark ? SchoolTheme.electricCyan : primaryColor),
                                const SizedBox(width: 8),
                                Text(role['label'] as String, style: const TextStyle(fontSize: 14)),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setStateModal(() {
                              selectedRoleId = val;
                            });
                          }
                        },
                      ),

                      // Tipo de profesor (si aplica)
                      if (isTeacher) ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          value: selectedTeacherType,
                          decoration: InputDecoration(
                            labelText: 'Tipo de Docente *',
                            prefixIcon: const Icon(Icons.category_outlined, size: 20),
                            filled: true,
                            fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(value: 'aula', child: Text('Profesor de Aula')),
                            DropdownMenuItem(value: 'taller', child: Text('Profesor de Taller')),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setStateModal(() {
                                selectedTeacherType = val;
                              });
                            }
                          },
                        ),
                      ],

                      const SizedBox(height: 16),
                      Text(
                        'Paneles y Módulos adicionales permitidos:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: availableDashboards.map((db) {
                          final id = db['id'] as String;
                          final label = db['label'] as String;
                          final icon = db['icon'] as IconData;
                          final isSelected = selectedDashboards.contains(id);
                          return FilterChip(
                            avatar: Icon(
                              icon,
                              size: 16,
                              color: isSelected ? Colors.white : (isDark ? SchoolTheme.textSecondary : Colors.black54),
                            ),
                            label: Text(
                              label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                color: isSelected ? Colors.white : (isDark ? SchoolTheme.textPrimary : Colors.black87),
                              ),
                            ),
                            selected: isSelected,
                            selectedColor: isDark ? SchoolTheme.electricBlue : primaryColor,
                            backgroundColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.withOpacity(0.12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            showCheckmark: false,
                            onSelected: (val) {
                              setStateModal(() {
                                if (val) {
                                  selectedDashboards.add(id);
                                } else {
                                  selectedDashboards.remove(id);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton.icon(
                  icon: isSubmitting
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.person_add_rounded, size: 16),
                  label: Text(isSubmitting ? 'Registrando...' : 'Crear Personal'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? SchoolTheme.electricBlue : primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final nombre = nameCtrl.text.trim();
                          final apellido = apellidoCtrl.text.trim();
                          final email = emailCtrl.text.trim();
                          final pass = passCtrl.text.trim();
                          final dni = dniCtrl.text.trim();

                          if (nombre.isEmpty || apellido.isEmpty || email.isEmpty || pass.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Por favor completa todos los campos obligatorios (*)'),
                                backgroundColor: Colors.orange,
                              ),
                            );
                            return;
                          }

                          setStateModal(() => isSubmitting = true);
                          final auth = Provider.of<AuthProvider>(context, listen: false);
                          try {
                            final fullName = '$nombre $apellido';
                            await ApiClient.postSchoolData(
                              auth.currentSchool!.apiUrl!,
                              '/users/',
                              {
                                'name': fullName,
                                'email': email,
                                'password': pass,
                                'dni': dni.isEmpty ? null : dni,
                                'role_id': selectedRoleId,
                                'tipo': isTeacher ? selectedTeacherType : null,
                                'dashboards': selectedDashboards,
                              },
                              auth.schoolToken!,
                            );

                            // Sincronizar en la tabla centralizada personal_institucional de Supabase
                            try {
                              final roleMap = candidateRoles.firstWhere(
                                (r) => r['id'] == selectedRoleId,
                                orElse: () => {'label': 'personal'},
                              )['label'].toString().toLowerCase();

                              String normalizedRole = 'personal';
                              if (roleMap.contains('admin')) {
                                normalizedRole = 'admin';
                              } else if (roleMap.contains('docente') || roleMap.contains('profesor')) {
                                normalizedRole = 'profesor';
                              } else if (roleMap.contains('secretaria')) {
                                normalizedRole = 'secretaria';
                              } else if (roleMap.contains('preceptor')) {
                                normalizedRole = 'preceptor';
                              } else if (roleMap.contains('pañol') || roleMap.contains('panol')) {
                                normalizedRole = 'panol';
                              } else if (roleMap.contains('bibliotec')) {
                                normalizedRole = 'bibliotecario';
                              } else if (roleMap.contains('oficina')) {
                                normalizedRole = 'oficina_alumnos';
                              }

                              await Supabase.instance.client.from('personal_institucional').upsert({
                                'escuela_id': auth.currentSchool!.id,
                                'dni': dni.isEmpty ? null : dni,
                                'nombre_completo': fullName,
                                'correo_electronico': email,
                                'contrasena': pass,
                                'rol_principal': normalizedRole,
                                'tipo_profesor': isTeacher ? selectedTeacherType : null,
                                'dashboards': selectedDashboards,
                                'activo': true,
                              }, onConflict: 'correo_electronico,escuela_id');
                            } catch (se) {
                              debugPrint('Aviso: no se pudo sincronizar personal con Supabase: $se');
                            }

                            Navigator.pop(context);
                            _loadActiveDashboardData();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Personal "$fullName" creado con éxito'),
                                backgroundColor: Colors.green.shade800,
                              ),
                            );
                          } catch (e) {
                            setStateModal(() => isSubmitting = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error al crear personal: $e'),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                        },
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Pestaña de Notificaciones y Comunicados para el Administrador
  Widget _buildAdminNotificationsTab() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final primaryColor = auth.getPrimaryColor();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // Action Bar
        Container(
          color: isDark ? SchoolTheme.surfaceDark : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isSmall = constraints.maxWidth < 420;
              final titleSection = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Comunicados Institucionales',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Emisión de avisos masivos y auditoría de alertas',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                    ),
                  ),
                ],
              );
              final actionButtons = Row(
                mainAxisSize: isSmall ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Actualizar',
                    color: isDark ? SchoolTheme.electricCyan : primaryColor,
                    onPressed: _fetchAdminNotifications,
                  ),
                  const SizedBox(width: 4),
                  isSmall
                      ? Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.campaign_rounded, size: 18),
                            label: const Text('Nuevo Aviso', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDark ? SchoolTheme.electricBlue : primaryColor,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                              elevation: 2,
                            ),
                            onPressed: () => _showBroadcastNotificationDialog(primaryColor),
                          ),
                        )
                      : ElevatedButton.icon(
                          icon: const Icon(Icons.campaign_rounded, size: 18),
                          label: const Text('Nuevo Aviso', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDark ? SchoolTheme.electricBlue : primaryColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                            elevation: 2,
                          ),
                          onPressed: () => _showBroadcastNotificationDialog(primaryColor),
                        ),
                ],
              );

              if (isSmall) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    titleSection,
                    const SizedBox(height: 10),
                    actionButtons,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: titleSection),
                  const SizedBox(width: 8),
                  actionButtons,
                ],
              );
            },
          ),
        ),
        Divider(height: 1, color: isDark ? SchoolTheme.borderSubtle : Colors.black12),

        // Listado de Notificaciones
        Expanded(
          child: _loadingAdminNotifications
              ? Center(child: CircularProgressIndicator(color: isDark ? SchoolTheme.electricBlue : primaryColor))
              : _adminNotifications.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.notifications_none_rounded,
                              size: 56,
                              color: isDark ? SchoolTheme.textSecondary.withOpacity(0.5) : Colors.black26,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Sin comunicados registrados',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Presiona "+ Nuevo Aviso" para enviar un comunicado institucional a toda la comunidad o a un grupo específico.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? SchoolTheme.textSecondary : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, SchoolTheme.safeBottomPadding(context, extra: 32)),
                      itemCount: _adminNotifications.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final notif = _adminNotifications[index];
                        final title = notif['title'] ?? 'Sin título';
                        final message = notif['message'] ?? '';
                        final type = (notif['type'] ?? 'info').toString().toLowerCase();
                        final createdAt = notif['created_at']?.toString() ?? '';

                        Color badgeBg;
                        Color badgeFg;
                        IconData icon;
                        String typeLabel = type.toUpperCase();

                        switch (type) {
                          case 'urgente':
                            badgeBg = Colors.red.withOpacity(0.15);
                            badgeFg = Colors.red;
                            icon = Icons.error_outline_rounded;
                            break;
                          case 'alerta':
                            badgeBg = Colors.amber.withOpacity(0.15);
                            badgeFg = Colors.amber.shade800;
                            icon = Icons.warning_amber_rounded;
                            break;
                          case 'comunicado':
                            badgeBg = Colors.blue.withOpacity(0.15);
                            badgeFg = Colors.blue;
                            icon = Icons.campaign_rounded;
                            break;
                          default:
                            badgeBg = Colors.teal.withOpacity(0.15);
                            badgeFg = Colors.teal;
                            icon = Icons.info_outline_rounded;
                            typeLabel = 'INFO';
                            break;
                        }

                        return Card(
                          color: isDark ? SchoolTheme.surfaceDark : Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: SchoolTheme.cardRadius,
                            side: BorderSide(color: isDark ? SchoolTheme.borderSubtle : Colors.black12, width: 1),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: badgeBg,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(icon, size: 14, color: badgeFg),
                                          const SizedBox(width: 4),
                                          Text(
                                            typeLabel,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: badgeFg,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                    if (createdAt.isNotEmpty)
                                      Text(
                                        createdAt,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: isDark ? SchoolTheme.textSecondary : Colors.black45,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  message,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isDark ? SchoolTheme.textSecondary : Colors.black87,
                                    height: 1.35,
                                  ),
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

  // Diálogo para emitir avisos/comunicados institucionales
  void _showBroadcastNotificationDialog(Color primaryColor) {
    final titleCtrl = TextEditingController();
    final messageCtrl = TextEditingController();
    String selectedTarget = 'all';
    String selectedType = 'comunicado';
    bool isSending = false;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final targetOptions = [
      {'id': 'all', 'label': 'Toda la Escuela (Personal, Alumnos y Tutores)'},
      {'id': 'personal', 'label': 'Todo el Personal (Docentes, Preceptores, Secretaría)'},
      {'id': 'profesor', 'label': 'Solo Docentes / Profesores'},
      {'id': 'alumnos_tutores', 'label': 'Todos los Alumnos y Tutores'},
      {'id': 'solo_tutores', 'label': 'Solo Tutores / Padres (Toda la escuela)'},
      {'id': 'solo_alumnos', 'label': 'Solo Alumnos (Toda la escuela)'},
      {'id': 'curso_alumnos_tutores', 'label': 'Curso específico: Alumnos y Tutores'},
      {'id': 'curso_solo_tutores', 'label': 'Curso específico: Solo Tutores'},
      {'id': 'curso_solo_alumnos', 'label': 'Curso específico: Solo Alumnos'},
      {'id': 'preceptor', 'label': 'Solo Preceptores'},
      {'id': 'secretaria', 'label': 'Solo Personal de Secretaría'},
    ];

    final typeOptions = [
      {'id': 'comunicado', 'label': 'Comunicado Institucional', 'icon': Icons.campaign_rounded, 'color': Colors.blue},
      {'id': 'info', 'label': 'Informativo General', 'icon': Icons.info_outline_rounded, 'color': Colors.teal},
      {'id': 'alerta', 'label': 'Alerta Escolar', 'icon': Icons.warning_amber_rounded, 'color': Colors.amber.shade800},
      {'id': 'urgente', 'label': 'Urgente / Importante', 'icon': Icons.error_outline_rounded, 'color': Colors.red},
    ];

    final Set<String> availableCoursesSet = {};
    for (final c in _adminCourses) {
      final name = c['nombre']?.toString().trim() ?? '';
      if (name.isNotEmpty) {
        availableCoursesSet.add(name);
      } else {
        final anio = c['anio']?.toString().trim() ?? '';
        final div = c['division']?.toString().trim() ?? '';
        final combined = '$anio $div'.trim();
        if (combined.isNotEmpty) availableCoursesSet.add(combined);
      }
    }
    if (availableCoursesSet.isEmpty) {
      availableCoursesSet.addAll([
        '1° 1ra', '1° 2da', '1° 3ra',
        '2° 1ra', '2° 2da', '2° 3ra',
        '3° 1ra', '3° 2da', '3° 3ra',
        '4° 1ra', '4° 2da', '4° 3ra',
        '5° 1ra', '5° 2da', '5° 3ra',
        '6° 1ra', '6° 2da', '6° 3ra',
        '7° 1ra', '7° 2da',
      ]);
    }
    final availableCourses = availableCoursesSet.toList();
    String selectedCurso = availableCourses.first;
    bool sendWhatsApp = true;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            final isCourseTarget = selectedTarget.startsWith('curso_');
            return AlertDialog(
              backgroundColor: isDark ? SchoolTheme.surfaceDark : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: SchoolTheme.dialogRadius),
              actionsOverflowButtonSpacing: 8,
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (isDark ? SchoolTheme.electricBlue : primaryColor).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.campaign_rounded, color: isDark ? SchoolTheme.electricCyan : primaryColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nuevo Comunicado',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                          ),
                        ),
                        Text(
                          'Enviar notificación institucional masiva',
                          style: TextStyle(fontSize: 11, color: isDark ? SchoolTheme.textSecondary : Colors.black54),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.75,
                  maxWidth: 500,
                ),
                child: SingleChildScrollView(
                  child: SizedBox(
                    width: MediaQuery.of(context).size.width * 0.9,
                    child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: titleCtrl,
                        decoration: InputDecoration(
                          labelText: 'Título del Comunicado *',
                          hintText: 'Ej: Suspensión de clases por jornada pedagógica',
                          prefixIcon: const Icon(Icons.title_rounded),
                          filled: true,
                          fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: messageCtrl,
                        maxLines: 4,
                        decoration: InputDecoration(
                          labelText: 'Mensaje / Contenido *',
                          hintText: 'Escribe el detalle del aviso o circular...',
                          alignLabelWithHint: true,
                          filled: true,
                          fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: selectedTarget,
                        decoration: InputDecoration(
                          labelText: 'Destinatarios *',
                          prefixIcon: const Icon(Icons.groups_rounded),
                          filled: true,
                          fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        isExpanded: true,
                        items: targetOptions.map((opt) => DropdownMenuItem<String>(
                          value: opt['id'] as String,
                          child: Text(
                            opt['label'] as String,
                            style: const TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        )).toList(),
                        onChanged: (val) {
                          if (val != null) setStateModal(() => selectedTarget = val);
                        },
                      ),
                      if (isCourseTarget) ...[
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          value: availableCourses.contains(selectedCurso) ? selectedCurso : availableCourses.first,
                          decoration: InputDecoration(
                            labelText: 'Seleccionar Curso / División *',
                            prefixIcon: const Icon(Icons.class_rounded),
                            filled: true,
                            fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          isExpanded: true,
                          items: availableCourses.map((c) => DropdownMenuItem<String>(
                            value: c,
                            child: Text(c, style: const TextStyle(fontSize: 13)),
                          )).toList(),
                          onChanged: (val) {
                            if (val != null) setStateModal(() => selectedCurso = val);
                          },
                        ),
                      ],
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: selectedType,
                        decoration: InputDecoration(
                          labelText: 'Tipo de Notificación *',
                          prefixIcon: const Icon(Icons.category_rounded),
                          filled: true,
                          fillColor: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade50,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        items: typeOptions.map((opt) {
                          final color = opt['color'] as Color;
                          final icon = opt['icon'] as IconData;
                          return DropdownMenuItem<String>(
                            value: opt['id'] as String,
                            child: Row(
                              children: [
                                Icon(icon, size: 18, color: color),
                                const SizedBox(width: 8),
                                Text(opt['label'] as String, style: const TextStyle(fontSize: 13)),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setStateModal(() => selectedType = val);
                        },
                      ),
                      const SizedBox(height: 14),
                      Container(
                        decoration: BoxDecoration(
                          color: sendWhatsApp
                              ? (isDark ? const Color(0xFF0F3822) : const Color(0xFFE8F5E9))
                              : (isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade100),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: sendWhatsApp
                                ? const Color(0xFF25D366).withOpacity(0.5)
                                : Colors.transparent,
                          ),
                        ),
                        child: SwitchListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                          secondary: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF25D366),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.chat_rounded, color: Colors.white, size: 20),
                          ),
                          title: const Text(
                            'Enviar por WhatsApp (Bot)',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                          subtitle: const Text(
                            'Emite el mensaje aislado por colegio con cabecera oficial',
                            style: TextStyle(fontSize: 11),
                          ),
                          value: sendWhatsApp,
                          activeColor: const Color(0xFF25D366),
                          onChanged: (val) => setStateModal(() => sendWhatsApp = val),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
                TextButton(
                  onPressed: isSending ? null : () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton.icon(
                  icon: isSending
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, size: 16),
                  label: Text(isSending ? 'Emitiendo...' : 'Enviar Comunicado'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? SchoolTheme.electricBlue : primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                  ),
                  onPressed: isSending
                      ? null
                      : () async {
                          final title = titleCtrl.text.trim();
                          final message = messageCtrl.text.trim();
                          if (title.isEmpty || message.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Por favor completa el título y el mensaje')),
                            );
                            return;
                          }
                          setStateModal(() => isSending = true);
                          final auth = Provider.of<AuthProvider>(context, listen: false);
                          try {
                            final res = await ApiClient.postSchoolData(
                              auth.currentSchool!.apiUrl!,
                              '/notifications/broadcast',
                              {
                                'title': title,
                                'message': message,
                                'type': selectedType,
                                'target': selectedTarget,
                                'curso': isCourseTarget ? selectedCurso : null,
                                'send_whatsapp': sendWhatsApp,
                              },
                              auth.schoolToken!,
                            );
                            Navigator.pop(context);
                            _fetchAdminNotifications();
                            final countMsg = res is Map && res['message'] != null
                                ? res['message']
                                : 'Comunicado enviado correctamente';
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('$countMsg'),
                                backgroundColor: Colors.green.shade800,
                              ),
                            );
                          } catch (e) {
                            setStateModal(() => isSending = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Error al enviar comunicado: $e')),
                            );
                          }
                        },
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showCreateCursoDialogAdmin(Color primaryColor) {
    String selectedAnio = '1ro';
    String selectedDivision = '1ra';
    String selectedTurno = 'Mañana';
    int? selectedPreceptorId;

    final preceptors = _fetchedData.where((u) {
      final dashboards = u['dashboards'] as List<dynamic>? ?? [];
      return dashboards.contains('preceptor');
    }).toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Nuevo Curso / División'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(labelText: 'Año', border: OutlineInputBorder()),
                    value: selectedAnio,
                    items: const [
                      DropdownMenuItem(value: '1ro', child: Text('1ro')),
                      DropdownMenuItem(value: '2do', child: Text('2do')),
                      DropdownMenuItem(value: '3ro', child: Text('3ro')),
                      DropdownMenuItem(value: '4to', child: Text('4to')),
                      DropdownMenuItem(value: '5to', child: Text('5to')),
                      DropdownMenuItem(value: '6to', child: Text('6to')),
                      DropdownMenuItem(value: '7mo', child: Text('7mo')),
                    ],
                    onChanged: (val) {
                      if (val != null) setDialogState(() { selectedAnio = val; });
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(labelText: 'División', border: OutlineInputBorder()),
                    value: selectedDivision,
                    items: const [
                      DropdownMenuItem(value: '1ra', child: Text('1ra')),
                      DropdownMenuItem(value: '2da', child: Text('2da')),
                      DropdownMenuItem(value: '3ra', child: Text('3ra')),
                      DropdownMenuItem(value: '4ta', child: Text('4ta')),
                      DropdownMenuItem(value: '5ta', child: Text('5ta')),
                      DropdownMenuItem(value: 'A', child: Text('A')),
                      DropdownMenuItem(value: 'B', child: Text('B')),
                      DropdownMenuItem(value: 'C', child: Text('C')),
                    ],
                    onChanged: (val) {
                      if (val != null) setDialogState(() { selectedDivision = val; });
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(labelText: 'Turno', border: OutlineInputBorder()),
                    value: selectedTurno,
                    items: const [
                      DropdownMenuItem(value: 'Mañana', child: Text('Mañana')),
                      DropdownMenuItem(value: 'Tarde', child: Text('Tarde')),
                      DropdownMenuItem(value: 'Vespertino', child: Text('Vespertino')),
                    ],
                    onChanged: (val) {
                      if (val != null) setDialogState(() { selectedTurno = val; });
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    decoration: const InputDecoration(labelText: 'Preceptor Asignado', border: OutlineInputBorder()),
                    value: selectedPreceptorId,
                    items: [
                      const DropdownMenuItem<int>(
                        value: null,
                        child: Text('Sin asignar'),
                      ),
                      ...preceptors.map((p) => DropdownMenuItem<int>(
                        value: p['id'],
                        child: Text(p['name'] ?? 'Preceptor'),
                      )),
                    ],
                    onChanged: (val) {
                      setDialogState(() { selectedPreceptorId = val; });
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                onPressed: () async {
                  final auth = Provider.of<AuthProvider>(context, listen: false);
                  final url = auth.currentSchool!.apiUrl!;
                  final token = auth.schoolToken!;
                  try {
                    await ApiClient.postSchoolData(
                      url,
                      '/cursos/',
                      {
                        'anio': selectedAnio,
                        'division': selectedDivision,
                        'turno': selectedTurno,
                        'preceptor_principal_id': selectedPreceptorId,
                      },
                      token,
                    );
                    Navigator.pop(ctx);
                    _loadActiveDashboardData();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Curso "$selectedAnio $selectedDivision" registrado con éxito')),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                    );
                  }
                },
                child: const Text('Crear'),
              ),
            ],
          );
        }
      ),
    );
  }

  void _showCreateMateriaDialogAdmin(Color primaryColor) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String? selectedCurso;
    int? selectedProfesorId;
    List<dynamic> cursos = [];
    List<dynamic> profesores = [];
    bool loadingData = true;

    String selectedTipo = 'aula';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateModal) {
          final auth = Provider.of<AuthProvider>(context, listen: false);
          final apiUrl = auth.currentSchool!.apiUrl!;
          final token = auth.schoolToken!;

          if (loadingData) {
            Future.wait([
              ApiClient.getSchoolData(apiUrl, '/materias/cursos', token),
              ApiClient.getSchoolData(apiUrl, '/profesores', token),
            ]).then((results) {
              setStateModal(() {
                cursos = [
                  '1er Año', '2do Año', '3er Año', '4to Año', '5to Año', '6to Año', '7mo Año',
                  ...results[0]
                ];
                profesores = results[1];
                loadingData = false;
              });
            }).catchError((_) {
              setStateModal(() => loadingData = false);
            });
          }

          return AlertDialog(
            title: const Text('Nueva Materia'),
            content: loadingData
                ? const SizedBox(height: 100, child: Center(child: CircularProgressIndicator()))
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre de Materia')),
                        const SizedBox(height: 8),
                        TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Descripción')),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          decoration: const InputDecoration(labelText: 'Curso', border: OutlineInputBorder()),
                          value: selectedCurso,
                          items: cursos.map<DropdownMenuItem<String>>((c) {
                            return DropdownMenuItem<String>(value: c.toString(), child: Text(c.toString()));
                          }).toList(),
                          onChanged: (val) => setStateModal(() => selectedCurso = val),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          decoration: const InputDecoration(labelText: 'Tipo de Materia', border: OutlineInputBorder()),
                          value: selectedTipo,
                          items: const [
                            DropdownMenuItem(value: 'aula', child: Text('Aula')),
                            DropdownMenuItem(value: 'taller', child: Text('Taller')),
                          ],
                          onChanged: (val) => setStateModal(() => selectedTipo = val!),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                          decoration: const InputDecoration(labelText: 'Profesor Asignado', border: OutlineInputBorder()),
                          value: selectedProfesorId,
                          items: profesores.map<DropdownMenuItem<int>>((p) {
                            final name = '${p['nombre'] ?? ''} ${p['apellido'] ?? ''}'.trim();
                            final tipoInfo = p['tipo'] == 'taller' ? ' (Taller)' : ' (Aula)';
                            return DropdownMenuItem<int>(value: p['id'] as int, child: Text((name.isNotEmpty ? name : 'Sin Nombre') + tipoInfo));
                          }).toList(),
                          onChanged: (val) => setStateModal(() => selectedProfesorId = val),
                        ),
                      ],
                    ),
                  ),

            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                onPressed: loadingData ? null : () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty || selectedCurso == null) return;
                  try {
                    await ApiClient.postSchoolData(
                      apiUrl,
                      '/materias/',
                      {
                        'nombre': name,
                        'descripcion': descCtrl.text.trim(),
                        'curso': selectedCurso,
                        'tipo': selectedTipo,
                        'profesor_id': selectedProfesorId,
                      },
                      token,
                    );
                    Navigator.pop(ctx);
                    _loadActiveDashboardData();
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Materia creada con éxito')));
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent));
                  }
                },
                child: const Text('Crear'),
              ),
            ],
          );
        },
      ),
    );
  }

  // Panel Oficina Alumnos: List of school students
  Widget _buildOfficeAlumnosList() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Filtrar los alumnos según la query de búsqueda (por Nombre, DNI o Legajo)
    final list = _fetchedData.where((item) {
      final name = '${item['nombre'] ?? ''} ${item['apellido'] ?? ''}'.toLowerCase();
      final dni = (item['dni'] ?? '').toString().toLowerCase();
      final legajo = (item['legajo'] ?? '').toString().toLowerCase();
      final query = _studentSearchQuery.toLowerCase();
      return name.contains(query) || dni.contains(query) || legajo.contains(query);
    }).toList();

    return Column(
      children: [
        // Buscador de Alumnos
        Padding(
          padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _studentSearchController,
                  decoration: SchoolTheme.inputDecoration(
                    hintText: 'Buscar por nombre, DNI o legajo...',
                    prefixIcon: Icons.search_rounded,
                    isDark: isDark,
                  ).copyWith(
                    suffixIcon: _studentSearchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 20),
                            onPressed: () {
                              _studentSearchController.clear();
                              setState(() {
                                _studentSearchQuery = '';
                              });
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  onChanged: (val) {
                    setState(() {
                      _studentSearchQuery = val;
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              // Botón Filtros por Año
              Container(
                decoration: BoxDecoration(
                  color: isDark ? SchoolTheme.surfaceElevated : Colors.grey.shade100,
                  borderRadius: SchoolTheme.pillRadius,
                  border: Border.all(color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300),
                ),
                child: IconButton(
                  icon: const Icon(Icons.filter_alt_rounded, color: SchoolTheme.electricCyan),
                  onPressed: () => _showSearchFiltersDialog(auth.getPrimaryColor()),
                  tooltip: 'Filtrar alumnos por año/estado',
                ),
              ),
              const SizedBox(width: 8),
              // Botón Agregar Legajo
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [SchoolTheme.electricBlue, SchoolTheme.primaryBlueDark],
                  ),
                  borderRadius: SchoolTheme.pillRadius,
                ),
                child: IconButton(
                  icon: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white),
                  onPressed: () => _showCreateStudentDialog(apiUrl, token),
                  tooltip: 'Registrar nuevo alumno',
                ),
              ),
            ],
          ),
        ),
        
        // Listado de Alumnos
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.people_outline_rounded,
                        size: 54,
                        color: isDark ? Colors.white24 : Colors.grey.withOpacity(0.4),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No se encontraron alumnos.',
                        style: TextStyle(
                          color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 8,
                    bottom: SchoolTheme.safeBottomPadding(context, extra: 32),
                  ),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = list[index];
                    final rawNombre = (item['nombre'] ?? item['name'] ?? '').toString().trim();
                    final cleanNombre = (rawNombre == 'null' || rawNombre == 'None') ? '' : rawNombre;
                    final rawApellido = (item['apellido'] ?? '').toString().trim();
                    final cleanApellido = (rawApellido == 'null' || rawApellido == 'None') ? '' : rawApellido;

                    String name = '$cleanNombre $cleanApellido'.trim();
                    if (name.isEmpty && item['user'] != null && item['user'] is Map) {
                      final uName = (item['user']['name'] ?? item['user']['nombre'] ?? '').toString().trim();
                      if (uName.isNotEmpty && uName != 'null' && uName != 'None') name = uName;
                    }
                    if (name.isEmpty) {
                      final tempDni = (item['dni'] ?? '').toString().trim();
                      name = (tempDni.isNotEmpty && tempDni != 'null') ? 'Alumno DNI $tempDni' : 'Alumno';
                    }

                    final rawDni = item['dni'] ?? (item['user'] != null ? item['user']['dni'] : null);
                    final dni = (rawDni != null && rawDni.toString().trim().isNotEmpty && rawDni.toString() != 'null') ? rawDni.toString().trim() : 'S/D';
                    final legajo = item['legajo']?.toString().replaceAll('null', '') ?? 'S/L';
                    
                    String egreso = '-';
                    String curso = 'S/C';
                    try {
                      final hist = item['historial'] as List<dynamic>? ?? [];
                      if (hist.isNotEmpty) {
                        int maxAnio = 0;
                        for (var h in hist) {
                          final anioStr = h['anio']?.toString() ?? '';
                          final anioInt = int.tryParse(anioStr) ?? 0;
                          if (anioInt > maxAnio) {
                            maxAnio = anioInt;
                          }
                        }
                        egreso = maxAnio > 0 ? maxAnio.toString() : '-';
                        curso = hist.last['curso']?.toString() ?? 'S/C';
                      }
                    } catch (e) {
                      debugPrint('Error parsing student history: $e');
                    }

                    return Container(
                      decoration: SchoolTheme.cardDecoration(isDark: isDark),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: SchoolTheme.cardRadius,
                          onTap: () {
                            _showStudentDetailDialog(apiUrl, token, item);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: SchoolTheme.electricBlue.withOpacity(0.12),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: SchoolTheme.electricBlue.withOpacity(0.3),
                                    ),
                                  ),
                                  child: const Center(
                                    child: Icon(Icons.school_rounded, color: SchoolTheme.electricCyan, size: 22),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'DNI: $dni  •  Legajo: $legajo',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                                        ),
                                      ),
                                      if (egreso != '-') ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          'Egreso: $egreso',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: SchoolTheme.electricBlue.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: SchoolTheme.electricBlue.withOpacity(0.3)),
                                  ),
                                  child: Text(
                                    curso,
                                    style: const TextStyle(
                                      color: SchoolTheme.electricCyan,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // Helper: Botón de acción compacto para el panel de Pañol
  Widget _buildPanolActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required bool filled,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: filled ? color : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: filled ? null : Border.all(color: color.withOpacity(0.6)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: filled ? Colors.white : color),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: filled ? Colors.white : color,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Panel Pañol: Sub-view de 3 pestañas (Categorías/Inventario, Pedidos, Préstamos activos)
  Widget _buildPanolList(Color secondary) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = auth.getPrimaryColor();
    final role = auth.currentUser?.roleName.toLowerCase() ?? '';
    final isPanolero = role == 'panolero' || role == 'panol' || role == 'superadmin' || role == 'admin';

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            color: isDark ? SchoolTheme.surfaceDark : Colors.white,
            child: TabBar(
              labelColor: isDark ? SchoolTheme.electricCyan : primaryColor,
              unselectedLabelColor: isDark ? SchoolTheme.textSecondary : Colors.black54,
              indicatorColor: isDark ? SchoolTheme.electricCyan : primaryColor,
              tabs: const [
                Tab(icon: Icon(Icons.handyman_rounded), text: 'Inventario'),
                Tab(icon: Icon(Icons.shopping_cart_rounded), text: 'Pedidos'),
                Tab(icon: Icon(Icons.assignment_rounded), text: 'Préstamos'),
              ],
            ),
          ),
          Divider(color: isDark ? SchoolTheme.borderSubtle : Colors.black12, height: 1),
          Expanded(
            child: TabBarView(
              children: [
                _buildPanolInventarioTab(primaryColor, secondary, isPanolero, apiUrl, token),
                _buildPanolPedidosTab(primaryColor, secondary, isPanolero, apiUrl, token),
                _buildPanolPrestamosTab(primaryColor, secondary, isPanolero, apiUrl, token),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanolInventarioTab(Color primaryColor, Color secondaryColor, bool isPanolero, String apiUrl, String token) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      children: [
        // Botones de gestión para panolero
        if (isPanolero)
          Container(
            color: isDark ? SchoolTheme.surfaceDark : Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                _buildPanolActionButton(
                  icon: Icons.category_rounded,
                  label: 'Categoría',
                  color: isDark ? SchoolTheme.electricCyan : primaryColor,
                  filled: false,
                  onTap: () => _showCrearCategoriaDialog(apiUrl, token, primaryColor),
                ),
                const SizedBox(width: 8),
                _buildPanolActionButton(
                  icon: Icons.label_rounded,
                  label: 'Tipo',
                  color: isDark ? SchoolTheme.electricCyan : primaryColor,
                  filled: false,
                  onTap: () => _showCrearTipoDialog(apiUrl, token, primaryColor),
                ),
                const SizedBox(width: 8),
                _buildPanolActionButton(
                  icon: Icons.build_circle_rounded,
                  label: 'Herramienta',
                  color: isDark ? SchoolTheme.electricBlue : primaryColor,
                  filled: true,
                  onTap: () => _showAgregarHerramientaDialog(apiUrl, token, primaryColor),
                ),
              ],
            ),
          ),
        if (isPanolero) Divider(color: isDark ? SchoolTheme.borderSubtle : Colors.black12, height: 1),
        // Lista de herramientas
        Expanded(
          child: _panolTools.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.construction_rounded, size: 48, color: isDark ? Colors.white24 : Colors.grey.withOpacity(0.4)),
                      const SizedBox(height: 12),
                      Text(
                        'No hay herramientas en el inventario.',
                        style: TextStyle(color: isDark ? SchoolTheme.textSecondary : Colors.black54),
                      ),
                      if (isPanolero) ...[
                        const SizedBox(height: 8),
                        Text('Usa los botones de arriba para agregar.', style: TextStyle(fontSize: 12, color: isDark ? SchoolTheme.textMuted : Colors.grey)),
                      ],
                    ],
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, SchoolTheme.safeBottomPadding(context, extra: 32)),
                  itemCount: _panolTools.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final tool = _panolTools[index];
                    final name = tool['name'] ?? 'Herramienta';
                    final barcode = tool['barcode'] ?? 'Sin código';
                    final stock = tool['stock'] ?? 0;
                    final typeName = tool['type_name'] ?? 'General';
                    final categoryName = tool['category_name'] ?? 'Taller';

                    return Card(
                      color: isDark ? SchoolTheme.surfaceDark : Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: SchoolTheme.cardRadius,
                        side: BorderSide(color: isDark ? SchoolTheme.borderSubtle : Colors.black12, width: 1),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isDark ? SchoolTheme.electricBlue.withOpacity(0.15) : primaryColor.withOpacity(0.1),
                          child: Icon(Icons.handyman_rounded, color: isDark ? SchoolTheme.electricCyan : primaryColor),
                        ),
                        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        subtitle: Text(
                          '[$categoryName > $typeName]\nCód: $barcode',
                          style: TextStyle(fontSize: 12, color: isDark ? SchoolTheme.textSecondary : Colors.black54),
                        ),
                        isThreeLine: true,
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: (stock > 0 ? SchoolTheme.success : SchoolTheme.danger).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: (stock > 0 ? SchoolTheme.success : SchoolTheme.danger).withOpacity(0.3)),
                          ),
                          child: Text(
                            'Stock: $stock',
                            style: TextStyle(
                              color: stock > 0 ? SchoolTheme.success : SchoolTheme.danger,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // Diálogos de gestión del Pañol (sólo panolero)
  void _showCrearCategoriaDialog(String apiUrl, String token, Color primaryColor) {
    final nameCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva Categoría'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: 'Nombre de categoría', border: OutlineInputBorder()),
            validator: (v) => v == null || v.isEmpty ? 'Campo requerido' : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                await ApiClient.postSchoolData(apiUrl, '/categories/', {'name': nameCtrl.text.trim()}, token);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Categoría creada con éxito')));
                _loadActiveDashboardData();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent));
              }
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
  }

  void _showCrearTipoDialog(String apiUrl, String token, Color primaryColor) {
    final nameCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    List<dynamic> categorias = [];
    int? selectedCategoryId;
    bool loadingCats = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) {
          if (loadingCats) {
            ApiClient.getSchoolData(apiUrl, '/categories/', token).then((data) {
              setStateDialog(() { categorias = data; loadingCats = false; });
            }).catchError((_) { setStateDialog(() { loadingCats = false; }); });
          }
          return AlertDialog(
            title: const Text('Nuevo Tipo de Herramienta'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Nombre del tipo (ej: Martillo)', border: OutlineInputBorder()),
                    validator: (v) => v == null || v.isEmpty ? 'Campo requerido' : null,
                  ),
                  const SizedBox(height: 12),
                  loadingCats
                      ? const CircularProgressIndicator()
                      : DropdownButtonFormField<int>(
                          decoration: const InputDecoration(labelText: 'Categoría', border: OutlineInputBorder()),
                          value: selectedCategoryId,
                          items: categorias.map<DropdownMenuItem<int>>((c) {
                            return DropdownMenuItem<int>(value: c['id'] as int, child: Text(c['name'] ?? ''));
                          }).toList(),
                          onChanged: (v) => setStateDialog(() => selectedCategoryId = v),
                          validator: (v) => v == null ? 'Selecciona una categoría' : null,
                        ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  try {
                    await ApiClient.postSchoolData(apiUrl, '/categories/types', {'name': nameCtrl.text.trim(), 'category_id': selectedCategoryId}, token);
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tipo creado con éxito')));
                    _loadActiveDashboardData();
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent));
                  }
                },
                child: const Text('Crear'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAgregarHerramientaDialog(String apiUrl, String token, Color primaryColor) {
    final nameCtrl = TextEditingController();
    final stockCtrl = TextEditingController(text: '1');
    final formKey = GlobalKey<FormState>();
    List<dynamic> tipos = [];
    int? selectedTypeId;
    bool loadingTypes = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) {
          if (loadingTypes) {
            ApiClient.getSchoolData(apiUrl, '/categories/types', token).then((data) {
              setStateDialog(() { tipos = data; loadingTypes = false; });
            }).catchError((_) { setStateDialog(() { loadingTypes = false; }); });
          }
          return AlertDialog(
            title: const Text('Agregar Herramienta'),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Nombre de herramienta', border: OutlineInputBorder()),
                      validator: (v) => v == null || v.isEmpty ? 'Campo requerido' : null,
                    ),
                    const SizedBox(height: 12),
                    loadingTypes
                        ? const CircularProgressIndicator()
                        : DropdownButtonFormField<int>(
                            decoration: const InputDecoration(labelText: 'Tipo', border: OutlineInputBorder()),
                            value: selectedTypeId,
                            items: tipos.map<DropdownMenuItem<int>>((t) {
                              return DropdownMenuItem<int>(
                                value: t['id'] as int,
                                child: Text('${t['name']} (${t['category_name'] ?? ''})', overflow: TextOverflow.ellipsis),
                              );
                            }).toList(),
                            onChanged: (v) => setStateDialog(() => selectedTypeId = v),
                            validator: (v) => v == null ? 'Selecciona un tipo' : null,
                          ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: stockCtrl,
                      decoration: const InputDecoration(labelText: 'Cantidad inicial', border: OutlineInputBorder()),
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Campo requerido';
                        if (int.tryParse(v) == null || int.parse(v) < 1) return 'Cantidad inválida';
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  try {
                    await ApiClient.postSchoolData(apiUrl, '/categories/tools', {
                      'name': nameCtrl.text.trim(),
                      'type_id': selectedTypeId,
                      'stock': int.parse(stockCtrl.text.trim()),
                    }, token);
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Herramienta agregada con éxito')));
                    _loadActiveDashboardData();
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent));
                  }
                },
                child: const Text('Agregar'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPanolPedidosTab(Color primaryColor, Color secondaryColor, bool isPanolero, String apiUrl, String token) {
    if (_panolOrders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shopping_cart_outlined, size: 48, color: Colors.grey.withOpacity(0.4)),
            const SizedBox(height: 12),
            Text(isPanolero ? 'No hay pedidos pendientes de entrega.' : 'No has realizado pedidos aún.'),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16, 16, 16, SchoolTheme.safeBottomPadding(context, extra: 32)),
      itemCount: _panolOrders.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final order = _panolOrders[index];
        final id = order['id'];
        final teacherName = order['user_name'] ?? order['profesor'] ?? 'Docente';
        final status = order['status'] ?? 'pendiente';
        final List<dynamic> items = order['items'] ?? [];

        Color statusColor = Colors.orange;
        if (status == 'preparado') statusColor = Colors.blue;
        if (status == 'entregado') statusColor = Colors.green;

        return Card(
          color: Theme.of(context).cardColor,
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Pedido #$id', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        status.toUpperCase(),
                        style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 10),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Solicitado por: $teacherName', style: const TextStyle(fontSize: 13, color: Colors.grey)),
                const SizedBox(height: 8),
                const Text('Herramientas:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                ...items.map((item) {
                  final toolName = item['tool_name'] ?? 'Herramienta';
                  final qty = item['quantity'] ?? 1;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8.0, top: 4),
                    child: Text('• $toolName (Cant: $qty)', style: const TextStyle(fontSize: 13)),
                  );
                }),
                if (isPanolero && status != 'entregado') ...[
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (status == 'pendiente')
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          onPressed: () async {
                            try {
                              await ApiClient.postSchoolData(apiUrl, '/orders/$id/prepare', {}, token);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Pedido marcado como preparado')),
                              );
                              _loadActiveDashboardData();
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                              );
                            }
                          },
                          child: const Text('Preparar'),
                        ),
                      if (status == 'preparado')
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          onPressed: () async {
                            try {
                              await ApiClient.postSchoolData(apiUrl, '/orders/$id/deliver', {
                                'barcodes': [],
                                'description_loan': 'Entregado al docente'
                              }, token);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Pedido entregado e inventario actualizado')),
                              );
                              _loadActiveDashboardData();
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                              );
                            }
                          },
                          child: const Text('Entregar'),
                        ),
                    ],
                  ),
                ]
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPanolPrestamosTab(Color primaryColor, Color secondaryColor, bool isPanolero, String apiUrl, String token) {
    if (_panolLoans.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assignment_turned_in_outlined, size: 48, color: Colors.grey.withOpacity(0.4)),
            const SizedBox(height: 12),
            const Text('No hay préstamos activos registrados.'),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16, 16, 16, SchoolTheme.safeBottomPadding(context, extra: 32)),
      itemCount: _panolLoans.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final loan = _panolLoans[index];
        final id = loan['id'];
        final description = loan['description_loan'] ?? 'Sin descripción';
        final status = loan['status'] ?? 'active';
        final isActive = status == 'active';
        final user = loan['user_name'] ?? 'Usuario';
        final tool = loan['tool_name'] ?? 'Herramienta';
        final borrowedAt = loan['borrowed_at'] ?? '-';

        return Card(
          color: Theme.of(context).cardColor,
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: Icon(
              isActive ? Icons.pending_actions_rounded : Icons.check_circle_outline_rounded,
              color: isActive ? secondaryColor : Colors.green,
            ),
            title: Text(tool, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('Solicitado por: $user\nFecha: $borrowedAt\nDetalle: $description'),
            isThreeLine: true,
            trailing: isPanolero && isActive
                ? ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: () => _showReturnLoanDialog(loan, apiUrl, token),
                    child: const Text('Devolver'),
                  )
                : Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isActive ? Colors.orange.withOpacity(0.15) : Colors.green.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isActive ? 'En Uso' : 'Devuelto',
                      style: TextStyle(color: isActive ? Colors.orange : Colors.green, fontWeight: FontWeight.bold, fontSize: 10),
                    ),
                  ),
          ),
        );
      },
    );
  }

  // Diálogo para registrar devolución de herramientas con botones +/- y nota
  void _showReturnLoanDialog(Map<String, dynamic> selectedLoan, String apiUrl, String token) {
    final userId = selectedLoan['user_id'];
    final descriptionLoan = selectedLoan['description_loan'];

    // Buscar préstamos activos relacionados
    final relatedLoans = _panolLoans.where((l) {
      final isSameUser = l['user_id'] == userId;
      final isActive = (l['status'] ?? 'active') == 'active';
      final isSameOrder = descriptionLoan != null && l['description_loan'] == descriptionLoan;
      return isActive && isSameUser && (isSameOrder || _panolLoans.length <= 5);
    }).toList();

    final Map<int, int> returnQuantities = {};
    for (var l in relatedLoans) {
      final int loanId = l['id'];
      final int maxQty = l['quantity'] is int ? l['quantity'] : int.tryParse(l['quantity'].toString()) ?? 1;
      returnQuantities[loanId] = maxQty;
    }

    final TextEditingController noteCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final primaryColor = auth.getPrimaryColor();
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return StatefulBuilder(
          builder: (context, setStateModal) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.8,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Devolución de Herramientas',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Docente: ${selectedLoan['user_name'] ?? 'Usuario'}',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),

                  // Lista de herramientas a devolver con botones +/-
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: relatedLoans.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final loanItem = relatedLoans[idx];
                        final loanId = loanItem['id'];
                        final toolName = loanItem['tool_name'] ?? 'Herramienta';
                        final maxQty = loanItem['quantity'] is int
                            ? loanItem['quantity']
                            : int.tryParse(loanItem['quantity'].toString()) ?? 1;
                        final currentQty = returnQuantities[loanId] ?? maxQty;

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      toolName,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Cantidad prestada: $maxQty',
                                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent),
                                    onPressed: () {
                                      if (currentQty > 0) {
                                        setStateModal(() {
                                          returnQuantities[loanId] = currentQty - 1;
                                        });
                                      }
                                    },
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: primaryColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '$currentQty / $maxQty',
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle_outline, color: Colors.green),
                                    onPressed: () {
                                      if (currentQty < maxQty) {
                                        setStateModal(() {
                                          returnQuantities[loanId] = currentQty + 1;
                                        });
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  // Campo de texto para nota / observaciones
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                    child: TextField(
                      controller: noteCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Nota u observación (opcional)',
                        hintText: 'Ej: Se devuelven en buen estado / 1 pinza sin devolver...',
                        prefixIcon: const Icon(Icons.note_alt_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),

                  // Botón para confirmar devolución
                  SafeArea(
                    top: false,
                    bottom: true,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        16.0,
                        8.0,
                        16.0,
                        24.0 + MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 3,
                          ),
                          onPressed: () async {
                            Navigator.pop(context);
                            try {
                              final noteText = noteCtrl.text.trim();
                              for (var l in relatedLoans) {
                                final loanId = l['id'];
                                final qtyReturned = returnQuantities[loanId] ?? (l['quantity'] as int);
                                
                                String finalNote = noteText;
                                if (finalNote.isEmpty) {
                                  finalNote = 'Devolución registrada en pañol ($qtyReturned/${l['quantity']})';
                                }

                                await ApiClient.postSchoolData(
                                  apiUrl,
                                  '/loans/$loanId/return',
                                  {
                                    'quantity_returned': qtyReturned,
                                    'description_return': finalNote,
                                  },
                                  token,
                                );
                              }

                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Row(
                                      children: [
                                        Icon(Icons.check_circle, color: Colors.white),
                                        SizedBox(width: 10),
                                        Text('Devolución registrada con éxito', style: TextStyle(fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                    backgroundColor: Colors.green,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                              _loadActiveDashboardData();
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error al devolver: $e'), backgroundColor: Colors.redAccent),
                                );
                              }
                            }
                          },
                          child: const Text('Confirmar Devolución', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        ),
                      ),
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

  void _showPendingTasksBottomSheet() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = auth.getPrimaryColor();
    final secondaryColor = auth.getSecondaryColor();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E2024) : Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Mis Tareas Pendientes',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _alumnoTasks.isEmpty
                        ? const Center(child: Text('¡No tienes tareas pendientes!'))
                        : ListView.separated(
                            padding: EdgeInsets.fromLTRB(16, 16, 16, SchoolTheme.safeBottomPadding(context, extra: 32)),
                            itemCount: _alumnoTasks.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final task = _alumnoTasks[index];
                              final title = task['titulo'] ?? 'Tarea';
                              final desc = task['descripcion'] ?? 'Sin descripción';
                              return Card(
                                color: Theme.of(context).cardColor,
                                elevation: 1,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: secondaryColor.withOpacity(0.15),
                                    child: Icon(Icons.assignment_late_rounded, color: secondaryColor),
                                  ),
                                  title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text(desc),
                                  trailing: Icon(Icons.chevron_right_rounded, color: primaryColor),
                                  onTap: () {
                                    Navigator.pop(context);
                                    showDialog(
                                      context: this.context,
                                      builder: (context) => _buildDeliverTaskDialog(task),
                                    );
                                  },
                                ),
                              );
                            },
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

  Widget _buildDeliverTaskDialog(dynamic task) {
    final commentController = TextEditingController();
    return AlertDialog(
      title: Text('Entregar Tarea: ${task['titulo']}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(task['descripcion'] ?? '', style: const TextStyle(fontSize: 13, color: Colors.grey)),
          const SizedBox(height: 16),
          TextField(
            controller: commentController,
            decoration: const InputDecoration(
              labelText: 'Comentario de la entrega (Opcional)',
              border: OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () async {
            final auth = Provider.of<AuthProvider>(context, listen: false);
            final apiUrl = auth.currentSchool?.apiUrl ?? '';
            final token = auth.schoolToken ?? '';
            try {
              await ApiClient.postSchoolData(
                apiUrl,
                '/campus/entregas',
                {
                  'tarea_id': task['id'],
                  'comentario': commentController.text.trim(),
                },
                token,
              );
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Trabajo entregado con éxito')),
              );
              _loadActiveDashboardData();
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
  }

  // Diálogo para pedir libros a Biblioteca (Alumno) - misma estructura que pedir herramientas
  void _showRequestBookDialog(String apiUrl, String token) {
    List<Map<String, dynamic>> cart = [];
    String dialogSearchQuery = '';
    List<dynamic> localBooks = List.from(_bibliotecaBooks);
    bool isLoadingBooksLocally = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final primaryColor = auth.getPrimaryColor();
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return StatefulBuilder(
          builder: (context, setStateModal) {
            if (localBooks.isEmpty && !isLoadingBooksLocally) {
              isLoadingBooksLocally = true;
              ApiClient.getSchoolData(apiUrl, '/biblioteca/libros/', token).then((data) {
                setStateModal(() {
                  localBooks = data;
                  isLoadingBooksLocally = false;
                });
              }).catchError((err) {
                setStateModal(() { isLoadingBooksLocally = false; });
              });
            }

            final filteredBooks = localBooks.where((b) {
              final titulo = (b['titulo'] ?? '').toString().toLowerCase();
              final autor = (b['autor'] ?? '').toString().toLowerCase();
              final q = dialogSearchQuery.toLowerCase();
              return titulo.contains(q) || autor.contains(q);
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: isDark ? Colors.white12 : Colors.black12)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Solicitar Préstamo de Libro', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                  ),
                  // Buscador
                  Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Buscar por título o autor...',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onChanged: (val) => setStateModal(() => dialogSearchQuery = val),
                    ),
                  ),
                  // Lista de libros
                  Expanded(
                    flex: 4,
                    child: isLoadingBooksLocally
                        ? const Center(child: CircularProgressIndicator())
                        : filteredBooks.isEmpty
                            ? const Center(child: Text('No se encontraron libros disponibles.'))
                            : ListView.builder(
                                itemCount: filteredBooks.length,
                                itemBuilder: (context, idx) {
                                  final book = filteredBooks[idx];
                                  final bookId = book['id'];
                                  final titulo = book['titulo'] ?? 'Libro';
                                  final autor = book['autor'] ?? '';
                                  final disponibles = book['copias_disponibles'] ?? 0;

                                  final cartIndex = cart.indexWhere((item) => item['libro_id'] == bookId);
                                  final cartQty = cartIndex != -1 ? cart[cartIndex]['quantity'] : 0;

                                  return ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: primaryColor.withOpacity(0.1),
                                      child: Icon(Icons.book_rounded, color: primaryColor),
                                    ),
                                    title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    subtitle: Text('Autor: $autor | Disponibles: $disponibles'),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (cartQty > 0) ...[
                                          IconButton(
                                            icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent),
                                            onPressed: () {
                                              setStateModal(() {
                                                if (cart[cartIndex]['quantity'] > 1) {
                                                  cart[cartIndex]['quantity']--;
                                                } else {
                                                  cart.removeAt(cartIndex);
                                                }
                                              });
                                            },
                                          ),
                                          Text('$cartQty', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                        ],
                                        IconButton(
                                          icon: const Icon(Icons.add_circle_outline, color: Colors.green),
                                          onPressed: () {
                                            if (disponibles <= cartQty) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('No hay más copias disponibles de este libro')),
                                              );
                                              return;
                                            }
                                            setStateModal(() {
                                              if (cartIndex != -1) {
                                                cart[cartIndex]['quantity']++;
                                              } else {
                                                cart.add({'libro_id': bookId, 'titulo': titulo, 'quantity': 1});
                                              }
                                            });
                                          },
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                  const Divider(height: 1),
                  // Resumen
                  Container(
                    padding: const EdgeInsets.all(12),
                    color: isDark ? Colors.black12 : Colors.grey.withOpacity(0.05),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Libros seleccionados: ${cart.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('Total ejemplares: ${cart.fold(0, (sum, item) => sum + (item['quantity'] as int))}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  // Botón enviar
                  SafeArea(
                    top: false,
                    bottom: true,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        16.0,
                        12.0,
                        16.0,
                        16.0 + MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: cart.isEmpty
                              ? null
                              : () async {
                                  Navigator.pop(context);
                                  final authInner = Provider.of<AuthProvider>(context, listen: false);
                                  final userId = authInner.currentUser?.id;
                                  try {
                                    for (final item in cart) {
                                      await ApiClient.postSchoolData(
                                        apiUrl,
                                        '/biblioteca/prestamos/',
                                        {'libro_id': item['libro_id'], 'user_id': userId},
                                        token,
                                      );
                                    }
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Solicitud de préstamo enviada con éxito')),
                                    );
                                    _loadActiveDashboardData();
                                  } catch (e) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Error al solicitar préstamo: $e'), backgroundColor: Colors.redAccent),
                                    );
                                  }
                                },
                          child: const Text('Solicitar Préstamo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        ),
                      ),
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

  // Panel Alumno: Tasks to deliver
  Widget _buildAlumnoTaskList(Color secondary) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final primaryColor = auth.getPrimaryColor();
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, SchoolTheme.safeBottomPadding(context, extra: 36)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tarjeta de bienvenida estilo Classroom
          Container(
            padding: const EdgeInsets.all(18.0),
            decoration: BoxDecoration(
              color: const Color(0xFF1E2024),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  offset: const Offset(0, 3),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1967D2).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Icon(Icons.school_rounded, color: Color(0xFF8AB4F8), size: 26),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Campus del Alumno',
                        style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Tus materias, tareas y recursos en un solo lugar.',
                        style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Banner rápido de acceso a Mis Calificaciones y Boletín
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: ElevatedButton.icon(
              icon: const Icon(Icons.grade_rounded, size: 18),
              label: const Text('Ver Mis Calificaciones y Boletín Oficial', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E293B),
                foregroundColor: SchoolTheme.electricCyan,
                side: BorderSide(color: SchoolTheme.electricCyan.withOpacity(0.4)),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              onPressed: () {
                setState(() {
                  _activeDashboardId = 'mis_notas';
                  _activeDashboardLabel = 'Mis Calificaciones';
                });
              },
            ),
          ),

          // Botones de acción rápida estilo pill
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.assignment_late_rounded, size: 18),
                  label: const Text('Tareas Pendientes', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF26292E),
                    foregroundColor: const Color(0xFFF9AB00),
                    side: const BorderSide(color: Colors.white12),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    elevation: 0,
                  ),
                  onPressed: () => _showPendingTasksBottomSheet(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.library_books_rounded, size: 18),
                  label: const Text('Pedir Libro', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1967D2),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    elevation: 0,
                  ),
                  onPressed: () => _showRequestBookDialog(apiUrl, token),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Sección de Materias Activas del Estudiante
          const Text(
            'Mis Materias Asignadas',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          if (_alumnoSubjects.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Icon(Icons.menu_book_rounded, size: 48, color: primaryColor.withOpacity(0.5)),
                    const SizedBox(height: 12),
                    const Text(
                      'No tienes materias asignadas',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'No se encontraron materias vigentes para tu curso.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          else
            ..._alumnoSubjects.map((subject) {
              return ClassroomSubjectCard(
                subject: subject,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MateriaDetailScreen(subject: subject, isTeacher: false),
                    ),
                  ).then((_) => _loadActiveDashboardData());
                },
              );
            }),
          const SizedBox(height: 24),

          // Préstamos de Biblioteca del Alumno (reales desde API)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Mis Préstamos de Biblioteca',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              if (_alumnoBookLoans.isNotEmpty)
                Text('${_alumnoBookLoans.length} préstamo(s)', style: TextStyle(color: primaryColor, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 10),
          if (_alumnoBookLoans.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Icon(Icons.local_library_rounded, size: 48, color: primaryColor.withOpacity(0.4)),
                    const SizedBox(height: 12),
                    const Text('No tienes préstamos de biblioteca activos.', textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    const Text('Usa el botón "Pedir Libro" para solicitar un préstamo.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
            )
          else
            ..._alumnoBookLoans.map((loan) {
              final titulo = loan['libro_titulo'] ?? 'Libro';
              final autor = loan['libro_autor'] ?? '';
              final devuelto = loan['devuelto'] == true;
              final fechaPrestamo = loan['fecha_prestamo'] ?? '-';
              final fechaDev = loan['fecha_devolucion'];
              return Card(
                color: Theme.of(context).cardColor,
                elevation: 1,
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  leading: Icon(
                    devuelto ? Icons.check_circle_outline_rounded : Icons.book_rounded,
                    color: devuelto ? Colors.green : primaryColor,
                  ),
                  title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('$autor\nPrestado: $fechaPrestamo${devuelto && fechaDev != null ? "\nDevuelto: $fechaDev" : ""}'),
                  isThreeLine: true,
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: (devuelto ? Colors.green : Colors.orange).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      devuelto ? 'Devuelto' : 'En préstamo',
                      style: TextStyle(color: devuelto ? Colors.green : Colors.orange, fontWeight: FontWeight.bold, fontSize: 10),
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // Panel Profesor: Courses / Subjects list
  Widget _buildPreceptorCoursesList(Color primary, Color secondary) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final userId = auth.currentUser?.id;

    final filteredCourses = _preceptorCourses.where((c) {
      if (_showAllCoursesCoverage) return true;
      return c['preceptor_principal_id'] == userId;
    }).toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        FutureBuilder<int>(
          future: SharedPreferences.getInstance().then((p) => (p.getStringList('pending_attendance_queue') ?? []).length),
          builder: (context, snapshot) {
            final count = snapshot.data ?? 0;
            if (count == 0) return const SizedBox.shrink();
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: SchoolTheme.warning.withOpacity(0.15),
                border: Border.all(color: SchoolTheme.warning.withOpacity(0.5)),
                borderRadius: SchoolTheme.cardRadius,
              ),
              child: Row(
                children: [
                  const Icon(Icons.wifi_off_rounded, color: SchoolTheme.warning),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Hay $count asistencia(s) tomadas offline pendientes de sincronizar.',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: SchoolTheme.warning),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.sync_rounded),
                    onPressed: () => _syncPendingAttendance(),
                    tooltip: 'Sincronizar Ahora',
                    color: SchoolTheme.warning,
                  ),
                ],
              ),
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Mostrar todos los cursos (cobertura)',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                ),
              ),
              Switch(
                value: _showAllCoursesCoverage,
                onChanged: (val) {
                  setState(() {
                    _showAllCoursesCoverage = val;
                  });
                },
                activeColor: isDark ? SchoolTheme.electricBlue : primary,
              ),
            ],
          ),
        ),
        Expanded(
          child: filteredCourses.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(
                      'No tienes cursos asignados. Activa "Mostrar todos" para ver la lista completa.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: isDark ? SchoolTheme.textSecondary : Colors.grey),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, SchoolTheme.safeBottomPadding(context, extra: 32)),
                  itemCount: filteredCourses.length,
                  itemBuilder: (context, index) {
                    final course = filteredCourses[index];
                    final courseId = course['id'];
                    final courseName = course['nombre'] ?? 'Curso';
                    final studentsInCourse = _preceptorStudents.where((s) => s['course_id'] == courseId).toList();
                    
                    return Card(
                      color: isDark ? SchoolTheme.surfaceDark : Colors.white,
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: SchoolTheme.cardRadius,
                        side: BorderSide(color: isDark ? SchoolTheme.borderSubtle : Colors.black12, width: 1),
                      ),
                      child: ExpansionTile(
                        title: Text(courseName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                        subtitle: Text(
                          'Turno: ${course['turno'] ?? ''} • ${studentsInCourse.length} alumnos',
                          style: TextStyle(fontSize: 12, color: isDark ? SchoolTheme.textSecondary : Colors.black54),
                        ),
                        leading: CircleAvatar(
                          backgroundColor: isDark ? SchoolTheme.electricBlue.withOpacity(0.15) : primary.withOpacity(0.1),
                          child: Icon(Icons.assignment_ind_rounded, color: isDark ? SchoolTheme.electricCyan : primary),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () => _showTakeAttendanceModal(courseId, courseName, primary),
                                  icon: const Icon(Icons.how_to_reg_rounded, size: 16),
                                  label: const Text('Asistencia', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isDark ? SchoolTheme.electricBlue : primary,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                                    elevation: 2,
                                  ),
                                ),
                                ElevatedButton.icon(
                                  onPressed: () => _showLoadGradesModal(courseId, courseName, primary),
                                  icon: const Icon(Icons.grade_rounded, size: 16),
                                  label: const Text('Notas', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isDark ? SchoolTheme.royalBlue : secondary,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                                    elevation: 2,
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _showCourseCalendarModal(courseName, primary),
                                  icon: const Icon(Icons.calendar_month_rounded, size: 16),
                                  label: const Text('Calendario', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: isDark ? SchoolTheme.electricCyan : primary,
                                    side: BorderSide(color: isDark ? SchoolTheme.electricBlue.withOpacity(0.5) : Colors.black26),
                                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _showManageStudentsModal(courseName, primary),
                                  icon: const Icon(Icons.group_rounded, size: 16),
                                  label: const Text('Alumnos', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: isDark ? SchoolTheme.electricCyan : primary,
                                    side: BorderSide(color: isDark ? SchoolTheme.electricBlue.withOpacity(0.5) : Colors.black26),
                                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _showWorkshopGroupsModal(courseName, primary),
                                  icon: const Icon(Icons.handyman_rounded, size: 16),
                                  label: const Text('Taller', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: isDark ? SchoolTheme.electricCyan : primary,
                                    side: BorderSide(color: isDark ? SchoolTheme.electricBlue.withOpacity(0.5) : Colors.black26),
                                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Divider(color: isDark ? SchoolTheme.borderSubtle : Colors.black12, height: 1),
                          ...studentsInCourse.map((student) {
                            final bool hasAlert = (student['consecutive_absences'] ?? 0) >= 6;
                            return ListTile(
                              title: Text(student['name'] ?? 'Alumno', style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                              subtitle: Text(
                                'Faltas totales: ${student['absences'] ?? 0} • Consecutivas: ${student['consecutive_absences'] ?? 0}',
                                style: TextStyle(fontSize: 12, color: isDark ? SchoolTheme.textSecondary : Colors.black54),
                              ),
                              trailing: hasAlert
                                  ? Tooltip(
                                      message: '¡Alerta! 6 o más inasistencias consecutivas.',
                                      child: const Icon(Icons.warning_amber_rounded, color: SchoolTheme.danger, size: 24),
                                    )
                                  : const Icon(Icons.check_circle_rounded, color: SchoolTheme.success, size: 20),
                            );
                          }).toList(),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showManageStudentsModal(String courseName, Color primary) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    List<dynamic> allStudents = [];
    bool loading = true;
    String searchQuery = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            if (loading) {
              ApiClient.getSchoolData(apiUrl, '/alumnos/', token).then((data) {
                setModalState(() {
                  allStudents = data;
                  loading = false;
                });
              }).catchError((_) {
                setModalState(() => loading = false);
              });
            }

            final course = _preceptorCourses.firstWhere((c) => c['nombre'] == courseName, orElse: () => null);
            final courseId = course != null ? course['id'] : 0;
            final studentsInThisCourse = _preceptorStudents.where((s) => s['course_id'] == courseId).toList();
            final inCourseIds = studentsInThisCourse.map((s) => s['id'] as int).toSet();

            final filteredAllStudents = allStudents.where((s) {
              final name = '${s['nombre']} ${s['apellido']}'.toLowerCase();
              final dni = (s['dni'] ?? '').toString();
              final query = searchQuery.toLowerCase();
              return (name.contains(query) || dni.contains(query)) && !inCourseIds.contains(s['id']);
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.8,
              padding: EdgeInsets.fromLTRB(16.0, 16.0, 16.0, SchoolTheme.safeBottomPadding(context, extra: 16.0)),
              child: Column(
                children: [
                  Text('Gestionar Alumnos - $courseName', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  const Text('Alumnos en el Curso:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Expanded(
                    flex: 3,
                    child: studentsInThisCourse.isEmpty
                        ? const Center(child: Text('No hay alumnos inscritos.'))
                        : ListView.builder(
                            itemCount: studentsInThisCourse.length,
                            itemBuilder: (context, idx) {
                              final student = studentsInThisCourse[idx];
                              final stName = (student['name'] != null && student['name'].toString().isNotEmpty)
                                  ? student['name']
                                  : '${student['nombre'] ?? ''} ${student['apellido'] ?? ''}'.trim();
                              final displayName = stName.isNotEmpty ? stName : 'Alumno';
                              final stDni = student['dni']?.toString() ?? '';
                              return ListTile(
                                title: Text(displayName),
                                subtitle: stDni.isNotEmpty ? Text('DNI: $stDni') : null,
                                trailing: IconButton(
                                  icon: const Icon(Icons.remove_circle, color: Colors.red),
                                  onPressed: () async {
                                    try {
                                      final dbStudent = allStudents.firstWhere((s) => '${s['nombre']} ${s['apellido']}' == student['name'] || s['id'] == student['id'], orElse: () => null);
                                      if (dbStudent == null) return;
                                      
                                      await ApiClient.postSchoolData(
                                        apiUrl,
                                        '/alumnos/${dbStudent['id']}/asignar-curso',
                                        {'curso': 'Sin asignar'},
                                        token,
                                      );
                                      _loadActiveDashboardData();
                                      setModalState(() {
                                        loading = true;
                                      });
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Alumno removido con éxito')),
                                      );
                                    } catch (e) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                                      );
                                    }
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                  const Divider(),
                  const Text('Añadir Alumno al Curso:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Buscar por Nombre o DNI',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) {
                      setModalState(() {
                        searchQuery = val;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    flex: 3,
                    child: loading
                        ? const Center(child: CircularProgressIndicator())
                        : filteredAllStudents.isEmpty
                            ? const Center(child: Text('No hay más alumnos para añadir.'))
                            : ListView.builder(
                                itemCount: filteredAllStudents.length,
                                itemBuilder: (context, idx) {
                                  final student = filteredAllStudents[idx];
                                  return ListTile(
                                    title: Text('${student['nombre']} ${student['apellido']}'),
                                    subtitle: Text('DNI: ${student['dni'] ?? ''}'),
                                    trailing: IconButton(
                                      icon: Icon(Icons.add_circle, color: primary),
                                      onPressed: () async {
                                        try {
                                          await ApiClient.postSchoolData(
                                            apiUrl,
                                            '/alumnos/${student['id']}/asignar-curso',
                                            {'curso': courseName},
                                            token,
                                          );
                                          _loadActiveDashboardData();
                                          setModalState(() {
                                            loading = true;
                                          });
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Alumno agregado con éxito')),
                                          );
                                        } catch (e) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                                          );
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
          },
        );
      },
    );
  }

  void _showWorkshopGroupsModal(String courseName, Color primary) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    
    final course = _preceptorCourses.firstWhere((c) => c['nombre'] == courseName, orElse: () => null);
    if (course == null) return;
    final courseId = course['id'];
    
    final studentsInCourse = _preceptorStudents.where((s) => s['course_id'] == courseId).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              padding: EdgeInsets.fromLTRB(16.0, 16.0, 16.0, SchoolTheme.safeBottomPadding(context, extra: 16.0)),
              child: Column(
                children: [
                  Text('Grupos de Taller - $courseName', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('Asigna cada alumno a su correspondiente sub-grupo para materias prácticas (Taller):', style: TextStyle(color: Colors.grey, fontSize: 12), textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  Expanded(
                    child: studentsInCourse.isEmpty
                        ? const Center(child: Text('No hay alumnos inscritos en este curso.'))
                        : ListView.separated(
                            itemCount: studentsInCourse.length,
                            separatorBuilder: (_, __) => const Divider(),
                            itemBuilder: (context, idx) {
                              final student = studentsInCourse[idx];
                              String? currentGroup = student['grupo_taller'];
                              if (currentGroup == null || currentGroup.trim().isEmpty) {
                                currentGroup = 'Sin Asignar';
                              }
                              
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: primary.withOpacity(0.1),
                                  child: Icon(Icons.handyman_rounded, color: primary, size: 18),
                                ),
                                title: Text(student['name'], style: const TextStyle(fontWeight: FontWeight.w600)),
                                trailing: DropdownButton<String>(
                                  value: currentGroup,
                                  items: ['Sin Asignar', 'Grupo 1', 'Grupo 2', 'Grupo A', 'Grupo B'].map((g) => DropdownMenuItem(
                                    value: g,
                                    child: Text(g, style: const TextStyle(fontSize: 13)),
                                  )).toList(),
                                  onChanged: (newVal) async {
                                    final valToSend = newVal == 'Sin Asignar' ? null : newVal;
                                    try {
                                      await ApiClient.postSchoolData(
                                        apiUrl,
                                        '/alumnos/${student['id']}/grupo-taller',
                                        {'grupo_taller': valToSend},
                                        token,
                                      );
                                      setModalState(() {
                                        student['grupo_taller'] = valToSend;
                                      });
                                      _loadActiveDashboardData();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Grupo de taller actualizado')),
                                      );
                                    } catch (e) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                                      );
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
          },
        );
      },
    );
  }

  void _showCourseCalendarModal(String courseName, Color primary) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    
    DateTime selectedDate = DateTime.now();
    List<dynamic> courseStudents = [];
    bool loading = true;
    String selectedShift = 'Mañana';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final now = selectedDate;
            final daysInMonth = DateUtils.getDaysInMonth(now.year, now.month);
            final firstDayOfWeek = DateTime(now.year, now.month, 1).weekday;
            
            final weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
            final months = ['Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre'];

            if (loading) {
              ApiClient.getSchoolData(apiUrl, '/asistencias/curso/$courseName', token).then((data) {
                setModalState(() {
                  courseStudents = data;
                  loading = false;
                });
              }).catchError((_) {
                setModalState(() => loading = false);
              });
            }

            final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
            
            return Container(
              height: MediaQuery.of(context).size.height * 0.9,
              padding: EdgeInsets.fromLTRB(16.0, 16.0, 16.0, SchoolTheme.safeBottomPadding(context, extra: 16.0)),
              child: Column(
                children: [
                  Text('Asistencias - $courseName', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios, size: 16),
                        onPressed: () {
                          setModalState(() {
                            selectedDate = DateTime(selectedDate.year, selectedDate.month - 1, 1);
                            loading = true;
                          });
                        },
                      ),
                      Text('${months[now.month - 1]} ${now.year}', style: TextStyle(color: primary, fontWeight: FontWeight.bold, fontSize: 16)),
                      IconButton(
                        icon: const Icon(Icons.arrow_forward_ios, size: 16),
                        onPressed: () {
                          setModalState(() {
                            selectedDate = DateTime(selectedDate.year, selectedDate.month + 1, 1);
                            loading = true;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedShift,
                    decoration: const InputDecoration(labelText: 'Turno', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'Mañana', child: Text('Mañana')),
                      DropdownMenuItem(value: 'Tarde', child: Text('Tarde')),
                      DropdownMenuItem(value: 'Taller', child: Text('Taller')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setModalState(() {
                          selectedShift = val;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: weekdays.map((w) => Expanded(
                      child: Center(
                        child: Text(w, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey, fontSize: 11)),
                      ),
                    )).toList(),
                  ),
                  const SizedBox(height: 4),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      childAspectRatio: 1.4,
                    ),
                    itemCount: daysInMonth + (firstDayOfWeek - 1),
                    itemBuilder: (context, index) {
                      if (index < firstDayOfWeek - 1) {
                        return const SizedBox.shrink();
                      }
                      final day = index - (firstDayOfWeek - 1) + 1;
                      final isSelected = day == selectedDate.day;
                      
                      // Contar ausentes en este día para el puntito rojo
                      final dayStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                      int absentCount = 0;
                      for (var student in courseStudents) {
                        final history = student['history'] as List<dynamic>? ?? [];
                        final hasAbsence = history.any((h) => h['fecha'] == dayStr && h['turno'] == selectedShift && h['estado'].toString().contains('Ausente'));
                        if (hasAbsence) absentCount++;
                      }

                      return InkWell(
                        onTap: () {
                          setModalState(() {
                            selectedDate = DateTime(selectedDate.year, selectedDate.month, day);
                          });
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: isSelected ? primary : Colors.transparent,
                            shape: BoxShape.circle,
                            border: isSelected ? null : Border.all(color: Colors.grey.shade300),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Text(
                                '$day',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: isSelected ? Colors.white : (Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black87),
                                ),
                              ),
                              if (absentCount > 0)
                                Positioned(
                                  bottom: 2,
                                  child: Container(
                                    width: 4,
                                    height: 4,
                                    decoration: const BoxDecoration(
                                      color: Colors.red,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Alumnos el día $dateStr ($selectedShift):', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: loading
                        ? const Center(child: CircularProgressIndicator())
                        : courseStudents.isEmpty
                            ? const Center(child: Text('No hay alumnos inscritos.'))
                            : ListView.builder(
                                itemCount: courseStudents.length,
                                itemBuilder: (context, idx) {
                                  final student = courseStudents[idx];
                                  final history = student['history'] as List<dynamic>? ?? [];
                                  
                                  final todayState = history.firstWhere(
                                    (h) => h['fecha'] == dateStr && h['turno'] == selectedShift,
                                    orElse: () => null,
                                  );
                                  
                                  String estado = todayState != null ? todayState['estado'] : 'Sin registrar';
                                  
                                  Color statusColor = Colors.grey;
                                  if (estado == 'Presente') statusColor = Colors.green;
                                  if (estado == 'Ausente') statusColor = Colors.red;
                                  if (estado == 'Justificado') statusColor = Colors.orange;
                                  if (estado == 'Tarde') statusColor = Colors.amber;

                                  return Card(
                                    margin: const EdgeInsets.symmetric(vertical: 4),
                                    child: ListTile(
                                      dense: true,
                                      title: Text(student['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: Text('Estado: $estado', style: TextStyle(color: statusColor, fontWeight: FontWeight.w600)),
                                      trailing: Wrap(
                                        spacing: 4,
                                        children: [
                                          if (estado == 'Ausente')
                                            ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: Colors.orange,
                                                foregroundColor: Colors.white,
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                minimumSize: const Size(60, 25),
                                              ),
                                              onPressed: () async {
                                                try {
                                                  await ApiClient.postSchoolData(
                                                    apiUrl,
                                                    '/asistencias/justificar',
                                                    {
                                                      'alumno_id': student['id'],
                                                      'fecha': dateStr,
                                                      'turno': selectedShift,
                                                      'estado': 'Justificado'
                                                    },
                                                    token,
                                                  );
                                                  setModalState(() {
                                                    loading = true;
                                                  });
                                                  _loadActiveDashboardData();
                                                } catch (e) {
                                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                                                }
                                              },
                                              child: const Text('Justificar', style: TextStyle(fontSize: 10)),
                                            ),
                                          DropdownButton<String>(
                                            underline: const SizedBox(),
                                            icon: const Icon(Icons.more_vert, size: 16),
                                            items: const [
                                              DropdownMenuItem(value: 'Presente', child: Text('Presente', style: TextStyle(fontSize: 12))),
                                              DropdownMenuItem(value: 'Ausente', child: Text('Ausente', style: TextStyle(fontSize: 12))),
                                              DropdownMenuItem(value: 'Justificado', child: Text('Justificado', style: TextStyle(fontSize: 12))),
                                              DropdownMenuItem(value: 'Tarde', child: Text('Tarde', style: TextStyle(fontSize: 12))),
                                            ],
                                            onChanged: (newStatus) async {
                                              if (newStatus == null) return;
                                              try {
                                                await ApiClient.postSchoolData(
                                                  apiUrl,
                                                  '/asistencias/justificar',
                                                  {
                                                    'alumno_id': student['id'],
                                                    'fecha': dateStr,
                                                    'turno': selectedShift,
                                                    'estado': newStatus
                                                  },
                                                  token,
                                                );
                                                setModalState(() {
                                                  loading = true;
                                                });
                                                _loadActiveDashboardData();
                                              } catch (e) {
                                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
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

  void _showTakeAttendanceModal(int courseId, String courseName, Color primary) {
    String selectedShift = 'Mañana';
    final studentsInCourse = _preceptorStudents.where((s) => s['course_id'] == courseId).toList();
    // Mapa local para manejar el estado de asistencia en el modal
    final Map<int, String> attendanceState = {
      for (var s in studentsInCourse) s['id']: 'Presente'
    };

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return FractionallySizedBox(
              heightFactor: 0.85,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.0, 16.0, 16.0, SchoolTheme.safeBottomPadding(context, extra: 16.0)),
                child: Column(
                  children: [
                    Text('Tomar Asistencia - $courseName', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      decoration: const InputDecoration(labelText: 'Turno', border: OutlineInputBorder()),
                      value: selectedShift,
                      items: ['Mañana', 'Tarde', 'Contra-turno / Taller'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                      onChanged: (v) {
                        setModalState(() { selectedShift = v!; });
                      },
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.builder(
                        itemCount: studentsInCourse.length,
                        itemBuilder: (context, index) {
                          final student = studentsInCourse[index];
                          final sId = student['id'];
                          return Card(
                            child: ListTile(
                              title: Text(student['name']),
                              subtitle: Row(
                                children: [
                                  Radio<String>(
                                    value: 'Presente',
                                    groupValue: attendanceState[sId],
                                    onChanged: (val) => setModalState(() => attendanceState[sId] = val!),
                                    activeColor: Colors.green,
                                  ),
                                  const Text('P'),
                                  Radio<String>(
                                    value: 'Ausente',
                                    groupValue: attendanceState[sId],
                                    onChanged: (val) => setModalState(() => attendanceState[sId] = val!),
                                    activeColor: Colors.red,
                                  ),
                                  const Text('A'),
                                  Radio<String>(
                                    value: 'Tarde',
                                    groupValue: attendanceState[sId],
                                    onChanged: (val) => setModalState(() => attendanceState[sId] = val!),
                                    activeColor: Colors.orange,
                                  ),
                                  const Text('T'),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    SafeArea(
                      top: false,
                      bottom: true,
                      child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white),
                        onPressed: () async {
                          final auth = Provider.of<AuthProvider>(context, listen: false);
                          final apiUrl = auth.currentSchool!.apiUrl!;
                          final token = auth.schoolToken!;
                          
                          final todayStr = DateTime.now().toIso8601String().split('T')[0];
                          
                          final List<Map<String, dynamic>> items = [];
                          attendanceState.forEach((key, value) {
                            items.add({
                              'alumno_id': key,
                              'estado': value
                            });
                          });
                          
                          final payload = {
                            'fecha': todayStr,
                            'turno': selectedShift,
                            'items': items
                          };

                          try {
                            await ApiClient.postSchoolData(
                              apiUrl,
                              '/asistencias/lote',
                              payload,
                              token
                            );
                            if (mounted) {
                              Navigator.pop(context);
                              _loadActiveDashboardData();
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Asistencia del turno $selectedShift guardada con éxito.')));
                            }
                          } catch (e) {
                            await _saveOfflineAttendance(payload, courseName);
                            if (mounted) {
                              Navigator.pop(context);
                              _loadActiveDashboardData();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('📱 Guardado OFFLINE. La asistencia de $courseName se sincronizará automáticamente al conectar a internet.'),
                                  backgroundColor: Colors.amber.shade900,
                                  duration: const Duration(seconds: 5),
                                  behavior: SnackBarBehavior.floating,
                                )
                              );
                            }
                          }
                        },
                        child: const Text('Guardar Asistencia'),
                      ),
                    ),
                  ),
                ],
                ),
              ),
            );
          }
        );
      }
    );
  }

  void _showLoadGradesModal(int courseId, String courseName, Color primary) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';

    PreceptorBoletinesModal.show(
      context,
      courseId: courseId,
      courseName: courseName,
      apiUrl: apiUrl,
      token: token,
    );
  }

  Widget _buildProfesorSubjectsList() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final secondaryColor = auth.getSecondaryColor();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, SchoolTheme.safeBottomPadding(context, extra: 36)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner de bienvenida estilo Classroom
          Container(
            padding: const EdgeInsets.all(18.0),
            decoration: BoxDecoration(
              color: const Color(0xFF1E2024),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  offset: const Offset(0, 3),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1967D2).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Icon(Icons.co_present_rounded, color: Color(0xFF8AB4F8), size: 26),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Gestión Docente',
                        style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Controla tus cursos, tareas y recursos desde la app.',
                        style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Botones de acción rápida estilo pill
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.add_task_rounded, size: 18),
                  label: const Text('Nueva Tarea', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1967D2),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    elevation: 0,
                  ),
                  onPressed: () => _showCreateTaskDialog(apiUrl, token),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.handyman_rounded, size: 18),
                  label: const Text('Pedir Pañol', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF26292E),
                    foregroundColor: const Color(0xFF8AB4F8),
                    side: const BorderSide(color: Colors.white12),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    elevation: 0,
                  ),
                  onPressed: () => _showRequestToolDialog(apiUrl, token),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 1. Sección de Herramientas en tu poder / Pendientes de Devolución ("Lo que debe")
          _buildTeacherOwedToolsSection(),

          // 2. Sección de Pedidos de Pañol de Hoy y botón de historial
          _buildTeacherTodayOrdersSection(secondaryColor),
          const SizedBox(height: 20),

          // 3. Sección de Materias Asignadas en Carpetas por Curso
          _buildTeacherCoursesAndSubjectsSection(auth),
        ],
      ),
    );
  }

  // --- MÉTODOS DE APOYO PARA PANEL DE PROFESOR ---

  bool _isOrderFromToday(dynamic order) {
    if (order is! Map) return false;
    final createdStr = order['created_at'];
    if (createdStr != null && createdStr.toString().isNotEmpty) {
      try {
        final dt = DateTime.parse(createdStr.toString()).toLocal();
        final now = DateTime.now();
        return dt.year == now.year && dt.month == now.month && dt.day == now.day;
      } catch (_) {}
    }
    final status = (order['status'] ?? '').toString().toLowerCase();
    return status == 'pendiente' || status == 'preparado' || status == 'listo';
  }

  String _formatOrderDate(dynamic dateVal) {
    if (dateVal == null) return '';
    try {
      final dt = DateTime.parse(dateVal.toString()).toLocal();
      final months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'];
      final hour = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      return '${dt.day} ${months[dt.month - 1]}, $hour:$min';
    } catch (_) {
      return dateVal.toString();
    }
  }

  // 1. Herramientas en poder del docente (Lo que debe)
  Widget _buildTeacherOwedToolsSection() {
    final deliveredOrders = _panolOrders.where((o) => (o['status'] ?? '').toString().toLowerCase() == 'entregado').toList();
    final hasActiveLoans = _teacherActiveLoans.isNotEmpty;
    final hasDeliveredOrders = deliveredOrders.isNotEmpty;

    if (!hasActiveLoans && !hasDeliveredOrders) return const SizedBox.shrink();

    final totalOwed = _teacherActiveLoans.length + deliveredOrders.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A1C0E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber.shade700.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.amber.withValues(alpha: 0.1),
            offset: const Offset(0, 3),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.amber.shade800.withValues(alpha: 0.25),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.assignment_late_rounded, color: Colors.amberAccent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Herramientas en tu poder',
                      style: TextStyle(color: Colors.amberAccent, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Pendientes de devolución al Pañol',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.amber.shade900.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade600.withValues(alpha: 0.6)),
                ),
                child: Text(
                  '$totalOwed por devolver',
                  style: const TextStyle(color: Colors.amberAccent, fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 10),

          // Loans activos
          if (hasActiveLoans)
            ..._teacherActiveLoans.map((loan) {
              final toolName = loan['tool_name'] ?? 'Herramienta';
              final qty = loan['quantity'] ?? 1;
              final time = loan['borrowed_at'] ?? '';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Row(
                  children: [
                    const Icon(Icons.handyman_rounded, size: 16, color: Colors.amberAccent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$toolName x$qty',
                        style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w500),
                      ),
                    ),
                    if (time.isNotEmpty)
                      Text(
                        time,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11.5),
                      ),
                  ],
                ),
              );
            }),

          // Pedidos entregados sin devolver
          if (hasDeliveredOrders)
            ...deliveredOrders.map((order) {
              final items = (order['items'] as List<dynamic>?) ?? [];
              final orderId = order['id'];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: items.map<Widget>((item) {
                  final toolName = item['tool_name'] ?? 'Herramienta';
                  final qty = item['quantity'] ?? 1;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: Row(
                      children: [
                        const Icon(Icons.handyman_rounded, size: 16, color: Colors.amberAccent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '$toolName x$qty (Pedido #$orderId)',
                            style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            }),

          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 14, color: Colors.white54),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Recuerda devolver las herramientas al pañol al finalizar tus actividades.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11.5, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 2. Pedidos de este día y botón para días anteriores
  Widget _buildTeacherTodayOrdersSection(Color secondaryColor) {
    final todayOrders = _panolOrders.where(_isOrderFromToday).toList();
    final pastOrders = _panolOrders.where((o) => !_isOrderFromToday(o)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Pedidos de Hoy',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            if (todayOrders.isNotEmpty)
              Text(
                '${todayOrders.length} pedido(s)',
                style: TextStyle(color: secondaryColor, fontSize: 13, fontWeight: FontWeight.bold),
              ),
          ],
        ),
        const SizedBox(height: 10),

        if (todayOrders.isEmpty)
          Card(
            color: Theme.of(context).cardColor,
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline_rounded, color: Colors.greenAccent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No tienes pedidos de herramientas realizados hoy.',
                      style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.7)),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ...todayOrders.map((order) => _buildPanolOrderCard(order)),

        // Botón a más detalles / días anteriores si existen pedidos
        if (pastOrders.isNotEmpty || _panolOrders.isNotEmpty) ...[
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.history_rounded, size: 17, color: Color(0xFF8AB4F8)),
              label: Text(
                pastOrders.isNotEmpty
                    ? 'Ver pedidos de días anteriores (${pastOrders.length})'
                    : 'Ver historial completo',
                style: const TextStyle(color: Color(0xFF8AB4F8), fontSize: 13, fontWeight: FontWeight.w600),
              ),
              onPressed: () => _showPastOrdersSheet(pastOrders.isNotEmpty ? pastOrders : _panolOrders),
            ),
          ),
        ],
      ],
    );
  }

  // Tarjeta de pedido individual
  Widget _buildPanolOrderCard(dynamic order) {
    final status = (order['status'] ?? 'pendiente').toString().toLowerCase();
    final items = (order['items'] as List<dynamic>?) ?? [];
    final dateStr = _formatOrderDate(order['created_at']);

    Color badgeBg = Colors.amber.withValues(alpha: 0.15);
    Color badgeFg = Colors.amber.shade800;
    String statusText = 'Pendiente';

    if (status == 'preparado' || status == 'listo') {
      badgeBg = Colors.blue.withValues(alpha: 0.15);
      badgeFg = const Color(0xFF8AB4F8);
      statusText = 'Listo para Retirar';
    } else if (status == 'entregado') {
      badgeBg = Colors.orange.withValues(alpha: 0.15);
      badgeFg = Colors.orangeAccent;
      statusText = 'Entregado (En uso)';
    } else if (status == 'devuelto') {
      badgeBg = Colors.green.withValues(alpha: 0.15);
      badgeFg = Colors.greenAccent;
      statusText = 'Devuelto';
    } else if (status == 'cancelado') {
      badgeBg = Colors.red.withValues(alpha: 0.15);
      badgeFg = Colors.redAccent;
      statusText = 'Cancelado';
    }

    return Card(
      color: const Color(0xFF1E2024),
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Colors.white12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      'Pedido #${order['id']}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                    ),
                    if (dateStr.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        '• $dateStr',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                      ),
                    ],
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(color: badgeFg, fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(color: Colors.white12, height: 1),
            const SizedBox(height: 8),
            ...items.map((item) {
              final toolName = item['tool_name'] ?? 'Herramienta';
              final qty = item['quantity'] ?? 1;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.0),
                child: Row(
                  children: [
                    const Icon(Icons.build_circle_outlined, size: 16, color: Color(0xFF8AB4F8)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('$toolName x$qty', style: const TextStyle(fontSize: 13, color: Colors.white)),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // Hoja inferior para pedidos de días anteriores / historial completo
  void _showPastOrdersSheet(List<dynamic> pastOrders) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF1E2024),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollCtrl) {
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, SchoolTheme.safeBottomPadding(context, extra: 36)),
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
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Historial de Pedidos al Pañol',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${pastOrders.length} pedido(s)',
                        style: const TextStyle(color: Color(0xFF8AB4F8), fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(color: Colors.white12, height: 1),
                  const SizedBox(height: 12),
                  Expanded(
                    child: pastOrders.isEmpty
                        ? const Center(
                            child: Text(
                              'No se encontraron pedidos de días anteriores.',
                              style: TextStyle(color: Colors.white54),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: pastOrders.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              return _buildPanolOrderCard(pastOrders[idx]);
                            },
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

  // 3. Materias Asignadas Agrupadas en Carpetas por Curso (Solo panel profesor)
  Widget _buildTeacherCoursesAndSubjectsSection(AuthProvider auth) {
    if (_fetchedData.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              Icon(Icons.menu_book_rounded, size: 48, color: auth.getPrimaryColor().withValues(alpha: 0.5)),
              const SizedBox(height: 12),
              const Text(
                'No tienes materias asignadas',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text(
                'No se encontraron asignaciones académicas vigentes para tu usuario.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    // Agrupar materias por curso
    final Map<String, List<dynamic>> subjectsByCourse = {};
    for (var subject in _fetchedData) {
      if (subject is! Map) continue;
      final rawCourse = subject['curso'] ?? subject['curso_nombre'] ?? subject['division'];
      final courseName = (rawCourse != null && rawCourse.toString().trim().isNotEmpty)
          ? rawCourse.toString().trim()
          : 'Materias Generales';
      subjectsByCourse.putIfAbsent(courseName, () => []).add(subject);
    }

    final sortedCourses = subjectsByCourse.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Mis Cursos y Materias',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              '${sortedCourses.length} curso(s) • ${_fetchedData.length} materia(s)',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12.5),
            ),
          ],
        ),
        const SizedBox(height: 12),

        ...sortedCourses.map((courseName) {
          final subjects = subjectsByCourse[courseName] ?? [];
          return _buildTeacherCourseFolder(courseName, subjects);
        }),
      ],
    );
  }

  // Carpeta de Curso para el panel de profesor
  Widget _buildTeacherCourseFolder(String courseName, List<dynamic> subjects) {
    final isExpanded = _expandedCourses[courseName] ?? true;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2024),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Encabezado de la Carpeta (Tappable)
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: isExpanded
                  ? const BorderRadius.vertical(top: Radius.circular(16))
                  : BorderRadius.circular(16),
              onTap: () {
                setState(() {
                  _expandedCourses[courseName] = !isExpanded;
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
                child: Row(
                  children: [
                    // Icono de carpeta estilizado
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isExpanded ? Icons.folder_open_rounded : Icons.folder_rounded,
                        color: const Color(0xFFF59E0B),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            courseName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${subjects.length} ${subjects.length == 1 ? 'materia asignada' : 'materias asignadas'}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      color: Colors.white70,
                      size: 24,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Contenido de la carpeta (Materias del curso)
          if (isExpanded) ...[
            const Divider(color: Colors.white12, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
              child: Column(
                children: subjects.map((subject) {
                  final sId = subject['id'] is int ? subject['id'] as int : int.tryParse(subject['id']?.toString() ?? '1') ?? 1;
                  final sNom = (subject['nombre'] ?? 'Materia').toString();

                  return Column(
                    children: [
                      ClassroomSubjectCard(
                        subject: subject,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => MateriaDetailScreen(subject: subject, isTeacher: true),
                            ),
                          ).then((_) => _loadActiveDashboardData());
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12, top: 2),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.grading_rounded, size: 16),
                            label: const Text('Cargar Pruebas y Notas con Fecha', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: SchoolTheme.electricCyan,
                              side: BorderSide(color: SchoolTheme.electricBlue.withOpacity(0.5)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            onPressed: () {
                              final auth = Provider.of<AuthProvider>(context, listen: false);
                              ProfesorEvaluacionesModal.show(
                                context,
                                materiaId: sId,
                                materiaNombre: sNom,
                                curso: courseName,
                                apiUrl: auth.currentSchool?.apiUrl ?? '',
                                token: auth.schoolToken ?? '',
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Panel Biblioteca: Dashboard de gestión de libros con pestañas
  Widget _buildBibliotecaList(Color secondary) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = auth.getPrimaryColor();

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: isDark ? SchoolTheme.surfaceElevated : Colors.white,
              border: Border(
                bottom: BorderSide(
                  color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade200,
                  width: 1,
                ),
              ),
            ),
            child: TabBar(
              labelColor: isDark ? SchoolTheme.electricCyan : primaryColor,
              unselectedLabelColor: isDark ? SchoolTheme.textSecondary : Colors.black54,
              indicatorColor: isDark ? SchoolTheme.electricCyan : primaryColor,
              indicatorWeight: 3,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              tabs: const [
                Tab(icon: Icon(Icons.menu_book_rounded), text: 'Catálogo'),
                Tab(icon: Icon(Icons.swap_horiz_rounded), text: 'Préstamos'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildBibliotecaCatalogoTab(primaryColor, secondary, apiUrl, token, isDark),
                _buildBibliotecaPrestamosTab(primaryColor, secondary, apiUrl, token, isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBibliotecaCatalogoTab(Color primaryColor, Color secondaryColor, String apiUrl, String token, bool isDark) {
    return Column(
      children: [
        // Botones de gestión
        Container(
          decoration: BoxDecoration(
            color: isDark ? SchoolTheme.surfaceDark : Colors.white,
            border: Border(
              bottom: BorderSide(
                color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade200,
                width: 1,
              ),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Nuevo Libro', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? SchoolTheme.electricBlue : primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                  ),
                  onPressed: () => _showCrearLibroDialog(apiUrl, token, primaryColor),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.library_add_rounded, size: 18),
                  label: const Text('Agregar Copias', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark ? SchoolTheme.electricCyan : primaryColor,
                    side: BorderSide(color: isDark ? SchoolTheme.electricBlue.withOpacity(0.5) : primaryColor),
                    shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => _showAgregarCopiasDialog(apiUrl, token, primaryColor),
                ),
              ),
            ],
          ),
        ),
        // Lista de libros
        Expanded(
          child: _bibliotecaBooks.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.local_library_rounded,
                        size: 48,
                        color: isDark ? Colors.white24 : Colors.grey.withOpacity(0.4),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No hay libros en el catálogo.',
                        style: TextStyle(
                          fontSize: 15,
                          color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Usa "Nuevo Libro" para agregar ejemplares.',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? SchoolTheme.textMuted : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 14,
                    bottom: SchoolTheme.safeBottomPadding(context, extra: 32),
                  ),
                  itemCount: _bibliotecaBooks.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final book = _bibliotecaBooks[index];
                    final titulo = book['titulo'] ?? 'Libro';
                    final autor = book['autor'] ?? 'Sin autor';
                    final editorial = book['editorial'] ?? '';
                    final total = book['copias_totales'] ?? 0;
                    final disponibles = book['copias_disponibles'] ?? 0;

                    return Container(
                      decoration: SchoolTheme.cardDecoration(isDark: isDark),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: SchoolTheme.electricBlue.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: SchoolTheme.electricBlue.withOpacity(0.3)),
                            ),
                            child: const Center(
                              child: Icon(Icons.book_rounded, color: SchoolTheme.electricCyan, size: 22),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  titulo,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${autor}${editorial.isNotEmpty ? " • $editorial" : ""}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: disponibles > 0
                                      ? SchoolTheme.success.withOpacity(0.15)
                                      : SchoolTheme.danger.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: disponibles > 0
                                        ? SchoolTheme.success.withOpacity(0.4)
                                        : SchoolTheme.danger.withOpacity(0.4),
                                  ),
                                ),
                                child: Text(
                                  'Disp: $disponibles',
                                  style: TextStyle(
                                    color: disponibles > 0 ? SchoolTheme.success : SchoolTheme.danger,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Total: $total',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark ? SchoolTheme.textMuted : Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildBibliotecaPrestamosTab(Color primaryColor, Color secondaryColor, String apiUrl, String token, bool isDark) {
    if (_bibliotecaLoans.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.swap_horiz_rounded,
              size: 48,
              color: isDark ? Colors.white24 : Colors.grey.withOpacity(0.4),
            ),
            const SizedBox(height: 12),
            Text(
              'No hay préstamos registrados.',
              style: TextStyle(
                fontSize: 15,
                color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 14,
        bottom: SchoolTheme.safeBottomPadding(context, extra: 32),
      ),
      itemCount: _bibliotecaLoans.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final loan = _bibliotecaLoans[index];
        final id = loan['id'];
        final titulo = loan['libro_titulo'] ?? 'Libro';
        final userName = loan['user_name'] ?? 'Usuario';
        final devuelto = loan['devuelto'] == true;
        final fechaPrestamo = loan['fecha_prestamo'] ?? '-';

        return Container(
          decoration: SchoolTheme.cardDecoration(isDark: isDark),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: devuelto ? SchoolTheme.success.withOpacity(0.15) : SchoolTheme.warning.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  devuelto ? Icons.check_circle_outline_rounded : Icons.pending_actions_rounded,
                  color: devuelto ? SchoolTheme.success : SchoolTheme.warning,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: isDark ? SchoolTheme.textPrimary : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Alumno: $userName  •  Fecha: $fechaPrestamo',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              devuelto
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: SchoolTheme.success.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: SchoolTheme.success.withOpacity(0.4)),
                      ),
                      child: const Text(
                        'Devuelto',
                        style: TextStyle(
                          color: SchoolTheme.success,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    )
                  : ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SchoolTheme.warning,
                        foregroundColor: Colors.black87,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                        elevation: 0,
                      ),
                      onPressed: () async {
                        try {
                          await ApiClient.postSchoolData(apiUrl, '/biblioteca/prestamos/$id/devolver', {}, token);
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Devolución registrada con éxito')));
                          _loadActiveDashboardData();
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent));
                        }
                      },
                      child: const Text('Devolver', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
            ],
          ),
        );
      },
    );
  }

  void _showCrearLibroDialog(String apiUrl, String token, Color primaryColor) {
    final tituloCtrl = TextEditingController();
    final autorCtrl = TextEditingController();
    final editorialCtrl = TextEditingController();
    final isbnCtrl = TextEditingController();
    final copiasCtrl = TextEditingController(text: '1');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuevo Libro'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: tituloCtrl,
                  decoration: const InputDecoration(labelText: 'Título', border: OutlineInputBorder()),
                  validator: (v) => v == null || v.isEmpty ? 'Campo requerido' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: autorCtrl,
                  decoration: const InputDecoration(labelText: 'Autor', border: OutlineInputBorder()),
                  validator: (v) => v == null || v.isEmpty ? 'Campo requerido' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: editorialCtrl,
                  decoration: const InputDecoration(labelText: 'Editorial (Opcional)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: isbnCtrl,
                  decoration: const InputDecoration(labelText: 'ISBN (Opcional)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: copiasCtrl,
                  decoration: const InputDecoration(labelText: 'Cantidad de copias', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Campo requerido';
                    if (int.tryParse(v) == null || int.parse(v) < 1) return 'Cantidad inválida';
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                await ApiClient.postSchoolData(apiUrl, '/biblioteca/libros/', {
                  'titulo': tituloCtrl.text.trim(),
                  'autor': autorCtrl.text.trim(),
                  'editorial': editorialCtrl.text.trim().isEmpty ? null : editorialCtrl.text.trim(),
                  'isbn': isbnCtrl.text.trim().isEmpty ? null : isbnCtrl.text.trim(),
                  'copias_totales': int.parse(copiasCtrl.text.trim()),
                }, token);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Libro creado con éxito')));
                _loadActiveDashboardData();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent));
              }
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
  }

  void _showAgregarCopiasDialog(String apiUrl, String token, Color primaryColor) {
    final cantidadCtrl = TextEditingController(text: '1');
    final formKey = GlobalKey<FormState>();
    int? selectedLibroId;
    List<dynamic> libros = List.from(_bibliotecaBooks);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Agregar Copias a Libro'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  decoration: const InputDecoration(labelText: 'Libro', border: OutlineInputBorder()),
                  value: selectedLibroId,
                  isExpanded: true,
                  items: libros.map<DropdownMenuItem<int>>((b) {
                    return DropdownMenuItem<int>(
                      value: b['id'] as int,
                      child: Text(b['titulo'] ?? '', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (v) => setStateDialog(() => selectedLibroId = v),
                  validator: (v) => v == null ? 'Selecciona un libro' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: cantidadCtrl,
                  decoration: const InputDecoration(labelText: 'Cantidad a agregar', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Campo requerido';
                    if (int.tryParse(v) == null || int.parse(v) < 1) return 'Cantidad inválida';
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                try {
                  await ApiClient.putSchoolData(
                    apiUrl,
                    '/biblioteca/libros/$selectedLibroId/agregar-copias',
                    {'cantidad': int.parse(cantidadCtrl.text.trim())},
                    token,
                  );
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copias agregadas con éxito')));
                  _loadActiveDashboardData();
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent));
                }
              },
              child: const Text('Agregar'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditUserDialog(Color primaryColor, Map<String, dynamic> userMap) {
    final nameCtrl = TextEditingController(text: userMap['name']);
    final emailCtrl = TextEditingController(text: userMap['email']);
    final passCtrl = TextEditingController();
    final dniCtrl = TextEditingController(text: userMap['dni']?.toString() ?? '');
    
    // Map system roles dynamically from _adminRoles or fallback to static list
    final systemRoles = _adminRoles.isNotEmpty
        ? _adminRoles.where((role) {
            final roleId = role['id'] as int?;
            final roleName = (role['name'] as String? ?? '').toLowerCase();
            return roleId != 5 && roleName != 'alumno';
          }).map((role) {
            final roleId = role['id'] as int;
            final roleName = role['name'] as String? ?? '';
            String label = roleName;
            switch (roleName.toLowerCase()) {
              case 'superadmin': label = 'Super Admin'; break;
              case 'admin': label = 'Administrador'; break;
              case 'secretaria':
              case 'secretario': label = 'Secretaría'; break;
              case 'preceptor': label = 'Preceptor'; break;
              case 'profesor': label = 'Docente / Profesor'; break;
              case 'bibliotecario': label = 'Bibliotecario'; break;
              case 'oficina_alumnos': label = 'Oficina de Alumnos'; break;
              case 'panol': label = 'Pañolero'; break;
            }
            return {'id': roleId, 'label': label};
          }).toList()
        : [
            {'id': 1, 'label': 'Super Admin'},
            {'id': 2, 'label': 'Administrador'},
            {'id': 9, 'label': 'Secretaría'},
            {'id': 8, 'label': 'Preceptor'},
            {'id': 3, 'label': 'Pañolero'},
            {'id': 4, 'label': 'Docente / Profesor'},
            {'id': 6, 'label': 'Oficina de Alumnos'},
            {'id': 7, 'label': 'Bibliotecario'},
          ];
    int selectedRoleId = userMap['role_id'] as int? ?? 
        (systemRoles.any((r) => r['label'] == 'Secretaría')
            ? systemRoles.firstWhere((r) => r['label'] == 'Secretaría')['id'] as int
            : (systemRoles.isNotEmpty ? systemRoles.first['id'] as int : 9));

    final availableDashboards = [
      {'id': 'secretaria', 'label': 'Secretaría'},
      {'id': 'ofalumnos', 'label': 'Of. Alumnos'},
      {'id': 'profesor', 'label': 'Profesor'},
      {'id': 'preceptor', 'label': 'Preceptor'},
      {'id': 'panol', 'label': 'Pañolero'},
      {'id': 'biblioteca', 'label': 'Bibliotecario'},
      {'id': 'admin', 'label': 'Administrador'},
    ];
    final selectedDashboards = List<String>.from(userMap['dashboards'] ?? []);
    String selectedTeacherType = userMap['tipo']?.toString() ?? 'aula';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            final selectedRole = systemRoles.firstWhere((r) => r['id'] == selectedRoleId, orElse: () => {'label': ''});
            final isTeacher = selectedRole['label'].toString().toLowerCase().contains('docente') || 
                              selectedRole['label'].toString().toLowerCase().contains('profesor') ||
                              selectedDashboards.contains('profesor');

            return AlertDialog(
              actionsOverflowButtonSpacing: 8,
              title: const Text('Editar Usuario'),
              content: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.75,
                  maxWidth: 500,
                ),
                child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre Completo')),
                    TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Correo Electrónico')),
                    TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Contraseña (Dejar en blanco para no cambiar)'), obscureText: true),
                    TextField(controller: dniCtrl, decoration: const InputDecoration(labelText: 'DNI (opcional)')),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      value: selectedRoleId,
                      decoration: const InputDecoration(labelText: 'Rol Principal', border: OutlineInputBorder()),
                      items: systemRoles.map((role) {
                        return DropdownMenuItem<int>(
                          value: role['id'] as int,
                          child: Text(role['label'] as String),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setStateModal(() {
                            selectedRoleId = val;
                          });
                        }
                      },
                    ),
                    if (isTeacher) ...[
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        value: selectedTeacherType,
                        decoration: const InputDecoration(labelText: 'Tipo de Profesor', border: OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(value: 'aula', child: Text('Profesor de Aula')),
                          DropdownMenuItem(value: 'taller', child: Text('Profesor de Taller')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setStateModal(() {
                              selectedTeacherType = val;
                            });
                          }
                        },
                      ),
                    ],
                    const SizedBox(height: 16),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Permisos (Paneles):', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    ...availableDashboards.map((db) {
                      final id = db['id']!;
                      final isSelected = selectedDashboards.contains(id);
                      return CheckboxListTile(
                        title: Text(db['label']!),
                        value: isSelected,
                        onChanged: (val) {
                          setStateModal(() {
                            if (val == true) {
                              selectedDashboards.add(id);
                            } else {
                              selectedDashboards.remove(id);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ],
                ),
              ),
            ),
            actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                  onPressed: () async {
                    if (nameCtrl.text.isEmpty || emailCtrl.text.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Completar campos requeridos')));
                      return;
                    }
                    final auth = Provider.of<AuthProvider>(context, listen: false);
                    try {
                      final Map<String, dynamic> body = {
                        'name': nameCtrl.text.trim(),
                        'email': emailCtrl.text.trim(),
                        'dni': dniCtrl.text.trim(),
                        'role_id': selectedRoleId,
                        'tipo': isTeacher ? selectedTeacherType : null,
                        'dashboards': selectedDashboards,
                      };

                      if (passCtrl.text.isNotEmpty) {
                        body['password'] = passCtrl.text;
                      }
                      await ApiClient.putSchoolData(
                        auth.currentSchool!.apiUrl!,
                        '/users/${userMap['id']}',
                        body,
                        auth.schoolToken!,
                      );
                      Navigator.pop(context);
                      _loadActiveDashboardData();
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuario actualizado')));
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                    }
                  },
                  child: const Text('Guardar'),
                ),
              ],
            );
          }
        );
      },
    );
  }

  void _showSearchFiltersDialog(Color primaryColor) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final yearCtrl = TextEditingController();
    String filterType = 'todos'; // 'todos', 'egresado', 'ingresante'
    
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text('Filtrar Alumnos'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: yearCtrl,
                      decoration: const InputDecoration(labelText: 'Año (ej: 2026)', border: OutlineInputBorder()),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: filterType,
                      decoration: const InputDecoration(labelText: 'Tipo de Alumno', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: 'todos', child: Text('Todos los cursantes')),
                        DropdownMenuItem(value: 'egresado', child: Text('Egresados')),
                        DropdownMenuItem(value: 'ingresante', child: Text('Ingresantes')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setStateDialog(() {
                            filterType = val;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                  onPressed: () {
                    final yearStr = yearCtrl.text.trim();
                    final year = int.tryParse(yearStr);
                    if (yearStr.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Por favor, ingrese un año'))
                      );
                      return;
                    }
                    Navigator.pop(ctx);
                    
                    final filtered = _fetchedData.where((item) {
                      final hist = item['historial'] as List<dynamic>? ?? [];
                      if (hist.isEmpty) return false;
                      
                      final years = hist.map((h) => int.tryParse(h['anio']?.toString() ?? '') ?? 0).toList();
                      if (years.isEmpty) return false;
                      final maxYear = years.reduce((a, b) => a > b ? a : b);
                      final minYear = years.reduce((a, b) => a < b ? a : b);
                      
                      if (filterType == 'egresado') {
                        final isEgresado = item['estado']?.toString().toLowerCase() == 'egresado';
                        return isEgresado && maxYear == year;
                      } else if (filterType == 'ingresante') {
                        return minYear == year;
                      } else {
                        return years.contains(year);
                      }
                    }).toList();

                    showDialog(
                      context: context,
                      builder: (context) {
                        return AlertDialog(
                          title: Text('Resultados ($filterType) en $yearStr (${filtered.length})'),
                          content: SizedBox(
                            width: double.maxFinite,
                            height: 400,
                            child: filtered.isEmpty
                                ? const Center(child: Text('No hay alumnos para este filtro.'))
                                : ListView.builder(
                                    itemCount: filtered.length,
                                    itemBuilder: (context, idx) {
                                      final g = filtered[idx];
                                      final hist = g['historial'] as List<dynamic>? ?? [];
                                      final hEntry = hist.firstWhere(
                                        (h) => (int.tryParse(h['anio']?.toString() ?? '') ?? 0) == year,
                                        orElse: () => null,
                                      );
                                      final curso = hEntry != null ? hEntry['curso']?.toString() ?? 'S/C' : 'S/C';
                                      
                                      return ListTile(
                                        title: Text('${g['nombre'] ?? ''} ${g['apellido'] ?? ''}'),
                                        subtitle: Text('DNI: ${g['dni']} | Legajo: ${g['legajo'] ?? ''}'),
                                        trailing: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Colors.blue.withOpacity(0.15),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            curso,
                                            style: const TextStyle(fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        onTap: () {
                                          Navigator.pop(context);
                                          _showStudentDetailDialog(apiUrl, token, g);
                                        },
                                      );
                                    },
                                  ),
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
                          ],
                        );
                      },
                    );
                  },
                  child: const Text('Filtrar'),
                ),
              ],
            );
          }
        );
      },
    );
  }

  void _showStudentDetailDialog(String apiUrl, String token, Map<String, dynamic> alumno) {
    final rawNom = (alumno['nombre'] ?? alumno['name'] ?? '').toString().trim();
    final cleanNom = (rawNom == 'null' || rawNom == 'None') ? '' : rawNom;

    final rawApe = (alumno['apellido'] ?? '').toString().trim();
    final cleanApe = (rawApe == 'null' || rawApe == 'None') ? '' : rawApe;

    String displayTitle = '$cleanNom $cleanApe'.trim();
    if (displayTitle.isEmpty && alumno['user'] != null && alumno['user'] is Map) {
      final uName = (alumno['user']['name'] ?? alumno['user']['nombre'] ?? '').toString().trim();
      if (uName.isNotEmpty && uName != 'null' && uName != 'None') displayTitle = uName;
    }
    if (displayTitle.isEmpty) {
      final tempDni = (alumno['dni'] ?? '').toString().trim();
      displayTitle = (tempDni.isNotEmpty && tempDni != 'null') ? 'Alumno DNI $tempDni' : 'Alumno';
    }

    final nombreCtrl = TextEditingController(text: cleanNom);
    final apellidoCtrl = TextEditingController(text: cleanApe);
    final dniCtrl = TextEditingController(text: (alumno['dni'] ?? '').toString().replaceAll('null', ''));
    final legajoCtrl = TextEditingController(text: alumno['legajo']?.toString().replaceAll('null', '') ?? '');
    final folioCtrl = TextEditingController(text: alumno['folio']?.toString().replaceAll('null', '') ?? '');
    
    final hist = List<Map<String, dynamic>>.from(
      (alumno['historial'] as List<dynamic>? ?? []).map((h) => Map<String, dynamic>.from(h))
    );
    
    List<dynamic> files = [];
    bool loadingFiles = true;

    showDialog(
      context: context,
      builder: (context) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final primaryColor = auth.getPrimaryColor();
        final secondaryColor = auth.getSecondaryColor();

        return StatefulBuilder(
          builder: (context, setStateModal) {
            if (loadingFiles) {
              ApiClient.getSchoolData(apiUrl, '/archivos/alumno/${alumno['id']}', token).then((data) {
                setStateModal(() {
                  files = data;
                  loadingFiles = false;
                });
              }).catchError((_) {
                setStateModal(() {
                  loadingFiles = false;
                });
              });
            }

            return AlertDialog(
              title: Text('Legajo: $displayTitle'),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Datos del Alumno', style: TextStyle(fontWeight: FontWeight.bold)),
                      TextField(controller: nombreCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
                      TextField(controller: apellidoCtrl, decoration: const InputDecoration(labelText: 'Apellido')),
                      TextField(controller: dniCtrl, decoration: const InputDecoration(labelText: 'DNI')),
                      TextField(controller: legajoCtrl, decoration: const InputDecoration(labelText: 'Legajo')),
                      TextField(controller: folioCtrl, decoration: const InputDecoration(labelText: 'Folio')),
                      const SizedBox(height: 16),
                      
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Historial Escolar', style: TextStyle(fontWeight: FontWeight.bold)),
                          TextButton.icon(
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text('Añadir Año'),
                            onPressed: () {
                              setStateModal(() {
                                hist.add({'anio': DateTime.now().year.toString(), 'curso': '1er año', 'repitio': false, 'observaciones': ''});
                              });
                            },
                          ),
                        ],
                      ),
                      ...hist.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final h = entry.value;
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          color: Theme.of(context).cardColor.withOpacity(0.5),
                          child: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        decoration: const InputDecoration(labelText: 'Año'),
                                        controller: TextEditingController(text: h['anio'])..selection = TextSelection.collapsed(offset: h['anio']?.toString().length ?? 0),
                                        keyboardType: TextInputType.number,
                                        onChanged: (v) => h['anio'] = v,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        decoration: const InputDecoration(labelText: 'Curso'),
                                        controller: TextEditingController(text: h['curso'])..selection = TextSelection.collapsed(offset: h['curso']?.toString().length ?? 0),
                                        onChanged: (v) => h['curso'] = v,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                                      onPressed: () {
                                        setStateModal(() {
                                          hist.removeAt(idx);
                                        });
                                      },
                                    ),
                                  ],
                                ),
                                CheckboxListTile(
                                  title: const Text('Repitió año', style: TextStyle(fontSize: 12)),
                                  value: h['repitio'] == true,
                                  dense: true,
                                  onChanged: (v) {
                                    setStateModal(() {
                                      h['repitio'] = v;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                      const SizedBox(height: 16),

                      const Text('Documentos de Legajo (PDF/Fotos)', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      loadingFiles
                          ? const Center(child: CircularProgressIndicator())
                          : files.isEmpty
                              ? const Text('No hay documentos subidos.', style: TextStyle(fontSize: 12, color: Colors.grey))
                              : Column(
                                  children: files.map((f) {
                                    final fName = f['nombre_archivo'] ?? 'Archivo';
                                    final fileId = f['id'];
                                    final fileUrl = '$apiUrl/archivos/file/$fileId';
                                    return ListTile(
                                      dense: true,
                                      leading: const Icon(Icons.file_present_rounded, color: Colors.blueGrey),
                                      title: Text(fName, overflow: TextOverflow.ellipsis),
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
                                  }).toList(),
                                ),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: secondaryColor, foregroundColor: Colors.black87),
                        icon: const Icon(Icons.upload_file_rounded),
                        label: const Text('Subir Documento / Foto'),
                        onPressed: () async {
                          await _pickAndUploadLegajo(alumno['id'], setStateModal, apiUrl, token, primaryColor);
                          setStateModal(() {
                            loadingFiles = true; // Trigger reload
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                  onPressed: () async {
                    if (nombreCtrl.text.isEmpty || apellidoCtrl.text.isEmpty || dniCtrl.text.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Completar campos requeridos')));
                      return;
                    }
                    try {
                      await ApiClient.putSchoolData(
                        apiUrl,
                        '/alumnos/${alumno['id']}',
                        {
                          'nombre': nombreCtrl.text.trim(),
                          'apellido': apellidoCtrl.text.trim(),
                          'dni': dniCtrl.text.trim(),
                          'legajo': legajoCtrl.text.trim(),
                          'folio': folioCtrl.text.trim(),
                          'historial': hist,
                        },
                        token,
                      );
                      Navigator.pop(context);
                      _loadActiveDashboardData();
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Datos del alumno guardados con éxito')));
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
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

  Future<void> _pickAndUploadLegajo(int alumnoId, StateSetter setStateModal, String apiUrl, String token, Color primaryColor) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles();
      if (result != null && result.files.single.path != null) {
        String filePath = result.files.single.path!;
        String fileName = result.files.single.name;

        var uri = Uri.parse('$apiUrl/archivos/upload');
        var request = http.MultipartRequest('POST', uri);
        request.headers['Authorization'] = 'Bearer $token';
        request.fields['alumno_id'] = alumnoId.toString();
        request.files.add(await http.MultipartFile.fromPath('file', filePath));

        var response = await request.send();
        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Documento $fileName subido con éxito')));
        } else {
          final resStr = await response.stream.bytesToString();
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al subir: $resStr')));
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  void _showMandatoryChangePasswordDialog(BuildContext context, AuthProvider auth) {
    final formKey = GlobalKey<FormState>();
    final currentPassController = TextEditingController();
    final newPassController = TextEditingController();
    final confirmPassController = TextEditingController();
    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: const [
                  Icon(Icons.security_rounded, color: SchoolTheme.electricBlue),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Cambio Obligatorio de Clave',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                ],
              ),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Por seguridad institucional, al ser tu primer ingreso o tras un reinicio de cuenta, debes actualizar tu clave temporal por una contraseña personal de al menos 6 caracteres.',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: currentPassController,
                        obscureText: obscureCurrent,
                        decoration: InputDecoration(
                          labelText: 'Contraseña Actual / Temporal',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(obscureCurrent ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setDialogState(() => obscureCurrent = !obscureCurrent),
                          ),
                        ),
                        validator: (v) => (v == null || v.isEmpty) ? 'Ingresa tu clave actual' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: newPassController,
                        obscureText: obscureNew,
                        decoration: InputDecoration(
                          labelText: 'Nueva Contraseña',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.key_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(obscureNew ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setDialogState(() => obscureNew = !obscureNew),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Ingresa la nueva clave';
                          if (v.length < 6) return 'Debe tener al menos 6 caracteres';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirmPassController,
                        obscureText: obscureConfirm,
                        decoration: InputDecoration(
                          labelText: 'Confirmar Nueva Contraseña',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.key_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(obscureConfirm ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setDialogState(() => obscureConfirm = !obscureConfirm),
                          ),
                        ),
                        validator: (v) {
                          if (v != newPassController.text) return 'Las contraseñas no coinciden';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                if (isSubmitting)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: CircularProgressIndicator(),
                  )
                else
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SchoolTheme.electricBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: SchoolTheme.pillRadius),
                    ),
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => isSubmitting = true);

                      final apiUrl = auth.currentSchool?.apiUrl;
                      final token = auth.schoolToken;

                      if (apiUrl == null || token == null) {
                        setDialogState(() => isSubmitting = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Sesión escolar no válida')),
                        );
                        return;
                      }

                      try {
                        await ApiClient.postSchoolData(
                          apiUrl,
                          '/auth/change-initial-password',
                          {
                            'current_password': currentPassController.text,
                            'new_password': newPassController.text,
                            'confirm_password': confirmPassController.text,
                          },
                          token,
                        );

                        if (auth.currentUser != null) {
                          final user = auth.currentUser!;
                          final updatedUser = User(
                            id: user.id,
                            email: user.email,
                            name: user.name,
                            roleName: user.roleName,
                            dni: user.dni,
                            domicilio: user.domicilio,
                            fechaNacimiento: user.fechaNacimiento,
                            acceptedTerms: user.acceptedTerms,
                            mustChangePassword: false,
                            accountStatus: 'ACTIVA',
                            identityStatus: user.identityStatus,
                          );
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setString('current_user', jsonEncode(updatedUser.toJson()));
                        }

                        if (context.mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('¡Contraseña actualizada con éxito!'),
                              backgroundColor: SchoolTheme.success,
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() => isSubmitting = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Error: ${e.toString().replaceAll("Exception: ", "")}'),
                              backgroundColor: SchoolTheme.danger,
                            ),
                          );
                        }
                      }
                    },
                    child: const Text('Actualizar Contraseña'),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  void _showCompleteProfileDialog(BuildContext context, AuthProvider auth) {
    final formKey = GlobalKey<FormState>();
    final dniController = TextEditingController(text: auth.currentUser?.dni);
    final domicilioController = TextEditingController(text: auth.currentUser?.domicilio);
    final fechaNacController = TextEditingController(text: auth.currentUser?.fechaNacimiento);
    bool acceptedTerms = auth.currentUser?.acceptedTerms ?? false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  Icon(Icons.assignment_ind_rounded, color: auth.getPrimaryColor()),
                  const SizedBox(width: 10),
                  const Text('Completar Perfil', style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Por favor, ingrese sus datos personales obligatorios para continuar operando en el sistema.',
                        style: TextStyle(fontSize: 13, color: Colors.grey),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: dniController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'DNI / Documento',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'El DNI es obligatorio';
                          }
                          if (!RegExp(r'^[0-9]{7,10}$').hasMatch(value.trim())) {
                            return 'Ingrese un DNI válido';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: domicilioController,
                        decoration: const InputDecoration(
                          labelText: 'Domicilio Completo',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.home_outlined),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'El domicilio es obligatorio';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: fechaNacController,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Fecha de Nacimiento',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.calendar_today_outlined),
                        ),
                        onTap: () async {
                          final initialDate = DateTime.tryParse(fechaNacController.text) ?? DateTime(2000, 1, 1);
                          final pickedDate = await showDatePicker(
                            context: context,
                            initialDate: initialDate,
                            firstDate: DateTime(1900),
                            lastDate: DateTime.now(),
                          );
                          if (pickedDate != null) {
                            setDialogState(() {
                              fechaNacController.text = pickedDate.toIso8601String().substring(0, 10);
                            });
                          }
                        },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'La fecha de nacimiento es obligatoria';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Checkbox(
                            value: acceptedTerms,
                            activeColor: auth.getPrimaryColor(),
                            onChanged: (val) {
                              setDialogState(() {
                                acceptedTerms = val ?? false;
                              });
                            },
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                _showPrivacyPolicySubDialog(context, auth);
                              },
                              child: const Text(
                                'Acepto los términos y políticas de privacidad',
                                style: TextStyle(
                                  fontSize: 12,
                                  decoration: TextDecoration.underline,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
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
                  child: const Text('Cerrar', style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: auth.getPrimaryColor(),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    if (formKey.currentState!.validate()) {
                      if (!acceptedTerms) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Debe aceptar los términos y condiciones')),
                        );
                        return;
                      }
                      
                      final success = await auth.updateProfile(
                        dni: dniController.text.trim(),
                        domicilio: domicilioController.text.trim(),
                        fechaNacimiento: fechaNacController.text,
                        acceptedTerms: acceptedTerms,
                      );
                      
                      if (success) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('¡Datos guardados con éxito!')),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Error al guardar los datos')),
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

  void _showPrivacyPolicySubDialog(BuildContext context, AuthProvider auth) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Políticas de Privacidad', style: TextStyle(fontWeight: FontWeight.bold)),
          content: const SingleChildScrollView(
            child: Text(
              'TÉRMINOS Y CONDICIONES DE USO\n\n'
              '1. INFORMACIÓN RECOPILADA:\n'
              'Recopilamos su DNI, domicilio y fecha de nacimiento de manera obligatoria para la correcta vinculación administrativa de su legajo escolar o docente.\n\n'
              '2. USO DE LOS DATOS:\n'
              'Los datos serán utilizados únicamente dentro del ámbito escolar para actas oficiales, asistencia, notas y trámites internos.\n\n'
              '3. CONFIDENCIALIDAD:\n'
              'La institución educativa garantiza que sus datos personales no serán compartidos con terceros con fines comerciales.',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Entendido'),
            ),
          ],
        );
      },
    );
  }
}

class SuperadminView extends StatefulWidget {
  const SuperadminView({super.key});

  @override
  State<SuperadminView> createState() => _SuperadminViewState();
}

class _SuperadminViewState extends State<SuperadminView> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        NavigationRail(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (int index) {
            setState(() {
              _selectedIndex = index;
            });
          },
          labelType: NavigationRailLabelType.all,
          backgroundColor: Theme.of(context).cardColor,
          selectedIconTheme: const IconThemeData(color: Colors.deepPurple),
          selectedLabelTextStyle: const TextStyle(color: Colors.deepPurple, fontWeight: FontWeight.bold),
          destinations: const [
            NavigationRailDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: Text('Colegios'),
            ),
            NavigationRailDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people),
              label: Text('Admins'),
            ),
            NavigationRailDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: Text('Ajustes'),
            ),
          ],
        ),
        const VerticalDivider(thickness: 1, width: 1),
        Expanded(
          child: _buildBody(),
        ),
      ],
    );
  }

  Widget _buildBody() {
    switch (_selectedIndex) {
      case 0:
        return const Center(child: Text('Gestión de Colegios (Alta/Baja/Modificación)\nPróximamente...'));
      case 1:
        return const Center(child: Text('Gestión de Administradores de Colegios\nPróximamente...'));
      case 2:
        return const Center(child: Text('Configuración Global y Estadísticas\nPróximamente...'));
      default:
        return const Center(child: Text('Seleccione una opción'));
    }
  }
}


