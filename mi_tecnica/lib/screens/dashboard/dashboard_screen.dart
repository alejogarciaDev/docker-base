import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import '../../providers/auth_provider.dart';
import '../../core/api/api_client.dart';
import 'materia_detail_screen.dart';
import 'carpetas_screen.dart';
import '../drive/file_preview_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import '../../core/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  // Listas de datos para el modulo de panol
  List<dynamic> _panolTools = [];
  List<dynamic> _panolOrders = [];
  List<dynamic> _panolLoans = [];

  // Listas de datos para el modulo de alumno
  List<dynamic> _alumnoSubjects = [];
  List<dynamic> _alumnoTasks = [];
  List<dynamic> _alumnoBookLoans = [];
  Map<String, dynamic>? _currentTeacherProfile;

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

      // Verificar tareas pendientes del perfil
      final user = auth.currentUser;
      if (user != null) {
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
    if (_activeDashboardId == 'ajustes' || _activeDashboardId == 'superadmin') {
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
          roles = await ApiClient.getSchoolData(url, '/roles/', token);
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
        setState(() {
          _fetchedData = users;
          _adminRoles = roles;
          _adminCourses = courses;
          _adminTeachers = teachers;
          _adminSubjects = subjects;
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
          tools = await ApiClient.getSchoolData(url, '/categories/tools', token);
        } catch (e) {
          debugPrint('Error al cargar herramientas: $e');
        }
        try {
          final role = auth.currentUser?.roleName.toLowerCase() ?? '';
          if (role == 'panolero' || role == 'panol') {
            orders = await ApiClient.getSchoolData(url, '/orders/pending', token);
          } else {
            orders = await ApiClient.getSchoolData(url, '/orders/my', token);
          }
        } catch (e) {
          debugPrint('Error al cargar pedidos: $e');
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
            tasks = await ApiClient.getSchoolData(url, '/campus/tareas', token);
          } catch (e) {
            debugPrint('Error al cargar tareas de alumno: $e');
          }
          try {
            bookLoans = await ApiClient.getSchoolData(url, '/biblioteca/prestamos', token);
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
            _alumnoBookLoans = bookLoans.where((p) => p['user_id'] == auth.currentUser?.id).toList();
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
        final books = await ApiClient.getSchoolData(url, '/biblioteca/libros', token);
        final loans = await ApiClient.getSchoolData(url, '/biblioteca/prestamos', token);
        setState(() {
          _bibliotecaBooks = books;
          _bibliotecaLoans = loans;
          _fetchedData = books;
          _isDataLoading = false;
        });
      } else if (_activeDashboardId == 'profesor') {
        final materias = await ApiClient.getSchoolData(url, '/materias/', token);
        Map<String, dynamic>? profile;
        try {
          profile = await ApiClient.getSchoolMapData(url, '/profesores/me', token);
        } catch (e) {
          debugPrint('Error al cargar perfil de profesor: $e');
        }
        setState(() {
          _currentTeacherProfile = profile;
          _fetchedData = materias;
          _isDataLoading = false;
        });
      } else if (_activeDashboardId == 'preceptor') {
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
        setState(() {
          _fetchedData = _preceptorCourses;
          _isDataLoading = false;
        });
      } else {
        setState(() {
          _isDataLoading = false;
        });
      }
    } catch (e) {
      final errorMsg = e.toString().replaceFirst('Exception: ', '');
      if (errorMsg.contains('401')) {
        setState(() {
          _dataError = 'Error de sesión o autorización (401). Intente recargar o inicie sesión de nuevo si persiste.';
          _isDataLoading = false;
        });
      } else {
        setState(() {
          _dataError = errorMsg;
          _isDataLoading = false;
        });
      }
    }
  }

  Future<void> _fetchSystemNotifications() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final url = auth.currentSchool?.apiUrl;
    final token = auth.schoolToken;
    if (url == null || token == null) return;
    try {
      final notifs = await ApiClient.getSchoolData(url, '/notifications/', token);
      final countRes = await ApiClient.getSchoolMapData(url, '/notifications/count/', token);
      setState(() {
        _systemNotifications = notifs;
        _unreadNotificationCount = countRes['unread'] ?? 0;
      });
    } catch (e) {
      debugPrint('Error fetching system notifications: $e');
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
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateSheet) {
            return Container(
              padding: const EdgeInsets.all(16),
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
                                  await ApiClient.postSchoolData(apiUrl, '/notifications/${n['id']}/read/', {}, token);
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
        return Icons.security_rounded;
      case 'profesor':
        return Icons.school_rounded;
      case 'preceptor':
        return Icons.supervisor_account_rounded;
      case 'alumno':
        return Icons.person_rounded;
      case 'panol':
        return Icons.inventory_2_rounded;
      case 'biblioteca':
        return Icons.local_library_rounded;
      case 'ofalumnos':
      case 'oficina_alumnos':
        return Icons.folder_rounded;
      default:
        return Icons.dashboard_rounded;
    }
  }

  void _showDashboardSwitcher() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 8, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  'Cambiar de Panel',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: auth.dashboards.length,
                  itemBuilder: (context, index) {
                    final db = auth.dashboards[index];
                    final id = db['id'];
                    final label = db['label'] ?? 'Panel';
                    final isSelected = id == _activeDashboardId;
                    return ListTile(
                      leading: Icon(_getDashboardIcon(id), color: isSelected ? auth.getPrimaryColor() : null),
                      title: Text(label, style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                      trailing: isSelected ? Icon(Icons.check_circle, color: auth.getPrimaryColor()) : null,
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
                    );
                  },
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: const Text('Cerrar Sesión', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  auth.logout();
                },
              ),
              const SizedBox(height: 8),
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
        '/auth/me/change-password/',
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
        backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF0F172A) : const Color(0xFFF3F4F6),
        body: _buildLoadingIndicator(context, primaryColor, 'Iniciando sesión...'),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF0F172A) : const Color(0xFFF3F4F6),
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: Text(
          _activeDashboardLabel,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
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
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      '$_unreadNotificationCount',
                      style: const TextStyle(
                        color: Colors.white,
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
        backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E293B) : Colors.white,
        child: Column(
          children: [
            // Custom Designed Header preventing overlaps (Clickable to Settings/Profile)
            GestureDetector(
              onTap: () {
                Navigator.pop(context); // Cerrar el Drawer
                setState(() {
                  _activeDashboardId = 'ajustes';
                  _activeDashboardLabel = 'Ajustes';
                });
                _loadActiveDashboardData();
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.only(top: 56, left: 20, right: 20, bottom: 20),
                color: primaryColor,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 34,
                      backgroundColor: Colors.white,
                      child: Text(
                        user.name.substring(0, 1).toUpperCase(),
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: primaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      user.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user.email,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withOpacity(0.85),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      user.roleName.toUpperCase(),
                      style: TextStyle(
                        color: secondaryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            // Sección de Tareas Pendientes (debajo del perfil en el Drawer)
            if (user != null && (user.dni == null || user.dni!.isEmpty || 
                                user.domicilio == null || user.domicilio!.isEmpty || 
                                user.fechaNacimiento == null || user.fechaNacimiento!.isEmpty || 
                                !user.acceptedTerms))
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.12),
                  border: Border.all(color: Colors.amber.withOpacity(0.4)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'Tareas Pendientes',
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Por favor, complete sus datos y acepte los términos.',
                      style: TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 32,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber,
                          foregroundColor: Colors.black87,
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
                padding: EdgeInsets.zero,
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
                      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: isSelected ? primaryColor.withOpacity(0.08) : Colors.transparent,
                      ),
                      child: ListTile(
                        leading: Icon(
                          _getDashboardIcon(id),
                          color: isSelected
                              ? primaryColor
                              : (Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black54),
                        ),
                        title: Text(
                          label,
                          style: TextStyle(
                            color: isSelected
                                ? primaryColor
                                : (Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87),
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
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
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ListTile(
                      leading: Icon(
                        Icons.cloud_queue_rounded,
                        color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black54,
                      ),
                      title: Text(
                        'Mis Archivos (Drive)',
                        style: TextStyle(
                          color: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87,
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
                  const Divider(),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: _activeDashboardId == 'ajustes' ? primaryColor.withOpacity(0.08) : Colors.transparent,
                    ),
                    child: ListTile(
                      leading: Icon(
                        Icons.settings_rounded,
                        color: _activeDashboardId == 'ajustes'
                            ? primaryColor
                            : (Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black54),
                      ),
                      title: Text(
                        'Ajustes',
                        style: TextStyle(
                          color: _activeDashboardId == 'ajustes'
                              ? primaryColor
                              : (Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87),
                          fontWeight: _activeDashboardId == 'ajustes' ? FontWeight.bold : FontWeight.normal,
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
            
            const Divider(),
            ListTile(
              leading: const Icon(Icons.exit_to_app_rounded, color: Colors.redAccent),
              title: const Text('Cerrar sesión', style: TextStyle(color: Colors.redAccent)),
              onTap: () {
                auth.logout();
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
      body: RefreshIndicator(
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
    );
  }

  Widget _buildActiveDashboardView(Color primary, Color secondary) {
    if (_activeDashboardId == 'ajustes') {
      return _buildSettingsView(primary, secondary);
    }

    if (_activeDashboardId == 'superadmin') {
      return const SuperadminView();
    }

    if (_fetchedData.isEmpty && _activeDashboardId != 'panol' && _activeDashboardId != 'biblioteca') {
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
              const SizedBox(height: 8),
              Text(
                'No se encontraron registros activos.',
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark ? Colors.white54 : Colors.black54,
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
        return _buildOfficeAlumnosList();
      case 'panol':
        return _buildPanolList(secondary);
      case 'alumno':
        return _buildAlumnoTaskList(secondary);
      case 'profesor':
        return _buildProfesorSubjectsList();
      case 'preceptor':
        return _buildPreceptorCoursesList(primary, secondary);
      case 'biblioteca':
        return _buildBibliotecaList(secondary);
      default:
        return Center(
          child: Text('Panel: $_activeDashboardLabel'),
        );
    }
  }

  // Settings Panel Layout
  Widget _buildSettingsView(Color primary, Color secondary) {
    final auth = Provider.of<AuthProvider>(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section Perfil de Usuario
          const Text(
            'Mi Perfil de Usuario',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Card(
            color: Theme.of(context).cardColor,
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: primary.withOpacity(0.1),
                        child: Icon(Icons.person_rounded, size: 36, color: primary),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              auth.currentUser?.name ?? 'Usuario',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              auth.currentUser?.email ?? '',
                              style: const TextStyle(fontSize: 13, color: Colors.grey),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: primary.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                (auth.currentUser?.roleName ?? 'Usuario').toUpperCase(),
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: primary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Row(
                    children: [
                      Icon(Icons.badge_outlined, size: 18, color: primary),
                      const SizedBox(width: 8),
                      const Text('DNI: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Expanded(
                        child: Text(
                          (auth.currentUser?.dni != null && auth.currentUser!.dni!.isNotEmpty) 
                              ? auth.currentUser!.dni! 
                              : 'No registrado',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.home_outlined, size: 18, color: primary),
                      const SizedBox(width: 8),
                      const Text('Domicilio: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Expanded(
                        child: Text(
                          (auth.currentUser?.domicilio != null && auth.currentUser!.domicilio!.isNotEmpty) 
                              ? auth.currentUser!.domicilio! 
                              : 'No registrado',
                          style: const TextStyle(fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.calendar_today_outlined, size: 18, color: primary),
                      const SizedBox(width: 8),
                      const Text('Nacimiento: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Expanded(
                        child: Text(
                          (auth.currentUser?.fechaNacimiento != null && auth.currentUser!.fechaNacimiento!.isNotEmpty) 
                              ? auth.currentUser!.fechaNacimiento! 
                              : 'No registrado',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => _showCompleteProfileDialog(context, auth),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.edit_outlined, size: 18),
                        SizedBox(width: 8),
                        Text('Editar Datos de Perfil', style: TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Section Preferences
          const Text(
            'Preferencias',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Card(
            color: Theme.of(context).cardColor,
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                SwitchListTile(
                  activeColor: primary,
                  title: const Text('Notificaciones Push'),
                  subtitle: const Text('Recibir avisos de nuevas tareas y préstamos', style: TextStyle(fontSize: 12)),
                  value: _pushNotificationsEnabled,
                  onChanged: (val) {
                    setState(() {
                      _pushNotificationsEnabled = val;
                    });
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Tema de la aplicación'),
                  subtitle: const Text('Elegir la apariencia visual del sistema', style: TextStyle(fontSize: 12)),
                  trailing: DropdownButton<String>(
                    value: auth.themeSetting,
                    dropdownColor: Theme.of(context).cardColor,
                    style: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color),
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
          const SizedBox(height: 24),

          // Section Change Password
          const Text(
            'Seguridad - Cambiar Contraseña',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Card(
            color: Theme.of(context).cardColor,
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(18.0),
              child: Form(
                key: _changePasswordFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _currentPasswordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Contraseña Actual',
                        border: OutlineInputBorder(),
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
                      decoration: const InputDecoration(
                        labelText: 'Nueva Contraseña',
                        border: OutlineInputBorder(),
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
                      decoration: const InputDecoration(
                        labelText: 'Confirmar Nueva Contraseña',
                        border: OutlineInputBorder(),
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
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Actualizar Contraseña', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 30),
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
                        '/campus/tareas',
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
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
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

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Pedido enviado con éxito al Pañol')),
                                  );
                                  _loadActiveDashboardData();
                                } catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Error al enviar pedido: $e'), backgroundColor: Colors.redAccent),
                                  );
                                }
                              },
                        child: const Text('Enviar Pedido al Pañolero', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
      length: 2,
      child: Column(
        children: [
          Container(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            child: TabBar(
              labelColor: primaryColor,
              unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
              indicatorColor: primaryColor,
              tabs: const [
                Tab(icon: Icon(Icons.people_alt_rounded), text: 'Usuarios'),
                Tab(icon: Icon(Icons.class_rounded), text: 'Cursos'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildAdminUsersTab(),
                _buildAdminCursosTab(),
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
        case 'alumno':
          return 'Alumnos';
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

    final filteredUsers = _fetchedData.where((u) {
      if (_selectedFilterRoleId == 0) return true;
      final roleId = u['role_id'] as int?;
      return roleId == _selectedFilterRoleId;
    }).toList();

    return Column(
      children: [
        Container(
          height: 50,
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text('Todos', style: TextStyle(fontSize: 12, color: _selectedFilterRoleId == 0 ? Colors.white : (isDark ? Colors.white70 : Colors.black87))),
                  selected: _selectedFilterRoleId == 0,
                  selectedColor: primaryColor,
                  backgroundColor: isDark ? const Color(0xFF334155) : Colors.grey.withOpacity(0.15),
                  onSelected: (val) {
                    if (val) {
                      setState(() {
                        _selectedFilterRoleId = 0;
                      });
                    }
                  },
                ),
              ),
              ..._adminRoles.map((role) {
                final roleId = role['id'] as int;
                final roleName = role['name'] as String? ?? '';
                final isSelected = _selectedFilterRoleId == roleId;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(getRoleLabel(roleName), style: TextStyle(fontSize: 12, color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87))),
                    selected: isSelected,
                    selectedColor: primaryColor,
                    backgroundColor: isDark ? const Color(0xFF334155) : Colors.grey.withOpacity(0.15),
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
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Usuarios del Sistema',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.person_add_rounded),
                label: const Text('Crear Usuario'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  _showCreateUserDialog(primaryColor);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: filteredUsers.isEmpty
              ? const Center(child: Text('No hay usuarios en este rol.'))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filteredUsers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = filteredUsers[index];
                    final name = item['name'] ?? 'Usuario';
                    final email = item['email'] ?? 'Sin email';
                    final dni = item['dni'] ?? 'Sin DNI';
                    final dashboards = (item['dashboards'] as List<dynamic>?)?.join(', ') ?? 'Ninguno';

                    return Card(
                      color: Theme.of(context).cardColor,
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Colors.blueGrey,
                          child: Icon(Icons.person, color: Colors.white),
                        ),
                        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('$email | DNI: $dni\nPaneles: $dashboards'),
                        isThreeLine: true,
                        trailing: IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blueGrey),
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
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Crear Curso/División', style: TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                  onPressed: () => _showCreateCursoDialogAdmin(primaryColor),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.menu_book_rounded, size: 16),
                  label: const Text('Crear Materia', style: TextStyle(fontSize: 12)),
                  onPressed: () => _showCreateMateriaDialogAdmin(primaryColor),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _adminCourses.isEmpty
              ? const Center(child: Text('No hay cursos creados.'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: years.map((yr) {
                    final yrCourses = _adminCourses.where((c) => getCursoAnio(c) == yr).toList();
                    if (yrCourses.isEmpty) return const SizedBox.shrink();
                    
                    return Card(
                      color: Theme.of(context).cardColor,
                      elevation: 1,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ExpansionTile(
                        leading: Icon(Icons.school, color: primaryColor),
                        title: Text(yr, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${yrCourses.length} división(es)'),
                        children: yrCourses.map((c) {
                          return ListTile(
                            title: Text(c['nombre'] ?? 'Sin Nombre', style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('Turno: ${c['turno'] ?? ''} | Preceptor: ${c['preceptor_principal_name'] ?? 'Sin asignar'}'),
                            trailing: const Icon(Icons.settings),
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
    final nameCtrl = TextEditingController();
    final apellidoCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final dniCtrl = TextEditingController();

    // Map system roles dynamically from _adminRoles or fallback to static list
    final systemRoles = _adminRoles.isNotEmpty
        ? _adminRoles.map((role) {
            final roleId = role['id'] as int;
            final roleName = role['name'] as String? ?? '';
            String label = roleName;
            switch (roleName.toLowerCase()) {
              case 'superadmin': label = 'Super Admin'; break;
              case 'admin': label = 'Administrador'; break;
              case 'profesor': label = 'Docente / Profesor'; break;
              case 'alumno': label = 'Alumno'; break;
              case 'bibliotecario': label = 'Bibliotecario'; break;
              case 'oficina_alumnos': label = 'Oficina de Alumnos'; break;
              case 'panol': label = 'Pañolero'; break;
            }
            return {'id': roleId, 'label': label};
          }).toList()
        : [
            {'id': 1, 'label': 'Super Admin'},
            {'id': 2, 'label': 'Administrador'},
            {'id': 3, 'label': 'Docente / Profesor'},
            {'id': 4, 'label': 'Alumno'},
            {'id': 5, 'label': 'Bibliotecario'},
            {'id': 6, 'label': 'Oficina de Alumnos'},
            {'id': 7, 'label': 'Pañolero'},
          ];
    int selectedRoleId = systemRoles.any((r) => r['label'] == 'Alumno')
        ? systemRoles.firstWhere((r) => r['label'] == 'Alumno')['id'] as int
        : (systemRoles.isNotEmpty ? systemRoles.first['id'] as int : 4);

    final availableDashboards = [
      {'id': 'profesor', 'label': 'Profesor'},
      {'id': 'panol', 'label': 'Pañolero'},
      {'id': 'biblioteca', 'label': 'Bibliotecario'},
      {'id': 'oficina_alumnos', 'label': 'Of. Alumnos'},
      {'id': 'admin', 'label': 'Administrador'},
    ];
    final selectedDashboards = <String>[];
    String selectedTeacherType = 'aula';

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
              title: const Text('Nuevo Usuario'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
                    TextField(controller: apellidoCtrl, decoration: const InputDecoration(labelText: 'Apellido')),
                    TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Correo Electrónico (Gmail)')),
                    TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Contraseña'), obscureText: true),
                    TextField(controller: dniCtrl, decoration: const InputDecoration(labelText: 'DNI')),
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
                      child: Text('Acceso a Dashboards adicionales:', style: TextStyle(fontWeight: FontWeight.bold)),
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
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                  onPressed: () async {
                    if (nameCtrl.text.isEmpty || apellidoCtrl.text.isEmpty || emailCtrl.text.isEmpty || passCtrl.text.isEmpty || dniCtrl.text.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Completar todos los campos requeridos')));
                      return;
                    }
                    final auth = Provider.of<AuthProvider>(context, listen: false);
                    try {
                      final fullName = '${nameCtrl.text.trim()} ${apellidoCtrl.text.trim()}';
                      
                      // 1. Registrar en el Backend Local de la Escuela
                      await ApiClient.postSchoolData(
                        auth.currentSchool!.apiUrl!,
                        '/users/',
                        {
                          'name': fullName,
                          'email': emailCtrl.text.trim(),
                          'password': passCtrl.text,
                          'dni': dniCtrl.text.trim(),
                          'role_id': selectedRoleId,
                          'tipo': isTeacher ? selectedTeacherType : null,
                          'dashboards': selectedDashboards,
                        },
                        auth.schoolToken!,
                      );

                      // 2. Registrar en la Base de Datos centralizada de Alumnos en Supabase (si es Alumno)
                      final selectedRole = systemRoles.firstWhere((r) => r['id'] == selectedRoleId, orElse: () => {'label': ''});
                      final bool isStudent = selectedRole['label'].toString().toLowerCase().contains('alumno') || selectedRoleId == 4;
                      if (isStudent) {
                        try {
                          await Supabase.instance.client.from('alumnos').insert({
                            'nombre_completo': nameCtrl.text.trim(),
                            'apellido': apellidoCtrl.text.trim(),
                            'dni': dniCtrl.text.trim(),
                            'correo_electronico': emailCtrl.text.trim(),
                            'contrasena': passCtrl.text,
                            'escuela_id': auth.currentSchool!.id,
                          });
                        } catch (se) {
                          debugPrint('Error registrando alumno en Supabase (advertencia): $se');
                        }
                      }

                      Navigator.pop(context);
                      _loadActiveDashboardData();
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuario creado con éxito')));
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                    }
                  },
                  child: const Text('Crear'),
                ),
              ],
            );
          }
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
                  decoration: InputDecoration(
                    hintText: 'Buscar alumno por nombre, DNI o legajo...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _studentSearchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _studentSearchController.clear();
                              setState(() {
                                _studentSearchQuery = '';
                              });
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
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
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: auth.getSecondaryColor()),
                icon: const Icon(Icons.filter_alt_rounded, color: Colors.black87),
                onPressed: () => _showSearchFiltersDialog(auth.getPrimaryColor()),
                tooltip: 'Filtrar alumnos por año/estado',
              ),
              const SizedBox(width: 8),
              // Botón Agregar Legajo
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: auth.getPrimaryColor()),
                icon: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white),
                onPressed: () => _showCreateStudentDialog(apiUrl, token),
                tooltip: 'Registrar nuevo alumno',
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
                      Icon(Icons.people_outline_rounded, size: 54, color: Colors.grey.withOpacity(0.4)),
                      const SizedBox(height: 12),
                      Text(
                        'No se encontraron alumnos.',
                        style: TextStyle(color: Colors.grey.withOpacity(0.7)),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = list[index];
                    final name = '${item['nombre'] ?? 'Alumno'} ${item['apellido'] ?? ''}'.trim();
                    final dni = item['dni']?.toString() ?? 'S/D';
                    final legajo = item['legajo']?.toString() ?? 'S/L';
                    
                    final hist = item['historial'] as List<dynamic>? ?? [];
                    final egreso = hist.isNotEmpty ? hist.map((h) => int.tryParse(h['anio']?.toString() ?? '') ?? 0).reduce((a, b) => a > b ? a : b).toString() : '-';
                    final curso = hist.isNotEmpty ? hist.last['curso']?.toString() ?? 'S/C' : 'S/C';

                    return Card(
                      color: Theme.of(context).cardColor,
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: auth.getPrimaryColor().withOpacity(0.1),
                          child: Icon(Icons.school, color: auth.getPrimaryColor()),
                        ),
                        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('DNI: $dni | Legajo: $legajo\nEgreso: $egreso'),
                        isThreeLine: true,
                        onTap: () {
                          _showStudentDetailDialog(apiUrl, token, item);
                        },
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: auth.getSecondaryColor().withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            curso,
                            style: TextStyle(
                              color: auth.getSecondaryColor(),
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

  // Panel Pañol: Sub-view de 3 pestañas (Categorías/Inventario, Pedidos, Préstamos activos)
  Widget _buildPanolList(Color secondary) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = auth.getPrimaryColor();
    final role = auth.currentUser?.roleName.toLowerCase() ?? '';
    final isPanolero = role == 'panolero' || role == 'panol';

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            child: TabBar(
              labelColor: primaryColor,
              unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
              indicatorColor: primaryColor,
              tabs: const [
                Tab(icon: Icon(Icons.construction_rounded), text: 'Inventario'),
                Tab(icon: Icon(Icons.shopping_cart_rounded), text: 'Pedidos'),
                Tab(icon: Icon(Icons.assignment_rounded), text: 'Préstamos'),
              ],
            ),
          ),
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
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.category_rounded, size: 16),
                    label: const Text('Categoría', style: TextStyle(fontSize: 13)),
                    onPressed: () => _showCrearCategoriaDialog(apiUrl, token, primaryColor),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.label_rounded, size: 16),
                    label: const Text('Tipo', style: TextStyle(fontSize: 13)),
                    onPressed: () => _showCrearTipoDialog(apiUrl, token, primaryColor),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Herramienta', style: TextStyle(fontSize: 13)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _showAgregarHerramientaDialog(apiUrl, token, primaryColor),
                  ),
                ),
              ],
            ),
          ),
        // Lista de herramientas
        Expanded(
          child: _panolTools.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.construction_rounded, size: 48, color: Colors.grey.withOpacity(0.4)),
                      const SizedBox(height: 12),
                      const Text('No hay herramientas en el inventario.'),
                      if (isPanolero) ...
                        [const SizedBox(height: 8), const Text('Usa los botones de arriba para agregar.', style: TextStyle(fontSize: 12, color: Colors.grey))],
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _panolTools.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final tool = _panolTools[index];
                    final name = tool['name'] ?? 'Herramienta';
                    final barcode = tool['barcode'] ?? 'Sin código';
                    final stock = tool['stock'] ?? 0;
                    final typeName = tool['type_name'] ?? 'General';
                    final categoryName = tool['category_name'] ?? 'Taller';

                    return Card(
                      color: Theme.of(context).cardColor,
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: primaryColor.withOpacity(0.1),
                          child: Icon(Icons.build_rounded, color: primaryColor),
                        ),
                        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('[$categoryName > $typeName]\nCód: $barcode'),
                        isThreeLine: true,
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: stock > 0 ? Colors.green.withOpacity(0.15) : Colors.red.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Stock: $stock',
                            style: TextStyle(
                              color: stock > 0 ? Colors.green : Colors.red,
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
      padding: const EdgeInsets.all(16),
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
      padding: const EdgeInsets.all(16),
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
                    onPressed: () async {
                      try {
                        await ApiClient.postSchoolData(apiUrl, '/loans/$id/return', {
                          'description_return': 'Devolución registrada en pañol'
                        }, token);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Devolución registrada con éxito')),
                        );
                        _loadActiveDashboardData();
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                        );
                      }
                    },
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

  void _showPendingTasksBottomSheet() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = auth.getPrimaryColor();
    final secondaryColor = auth.getSecondaryColor();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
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
                            padding: const EdgeInsets.all(16),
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
      backgroundColor: Colors.transparent,
      builder: (context) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final primaryColor = auth.getPrimaryColor();
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return StatefulBuilder(
          builder: (context, setStateModal) {
            if (localBooks.isEmpty && !isLoadingBooksLocally) {
              isLoadingBooksLocally = true;
              ApiClient.getSchoolData(apiUrl, '/biblioteca/libros', token).then((data) {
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
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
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
                                      '/biblioteca/prestamos',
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
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tarjeta de bienvenida
          Card(
            color: primaryColor,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Campus del Alumno',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Aquí verás tus materias, tareas y préstamos de biblioteca.',
                    style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Botones de acción rápida
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.assignment_late_rounded),
                  label: const Text('Tareas Pendientes'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: auth.getSecondaryColor(),
                    foregroundColor: Colors.black87,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _showPendingTasksBottomSheet(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.library_books_rounded),
                  label: const Text('Pedir Libro'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor.withOpacity(0.1),
                    foregroundColor: primaryColor,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
              final name = subject['nombre'] ?? 'Materia';
              final desc = subject['descripcion'] ?? 'Materia Escolar';
              return Card(
                color: Theme.of(context).cardColor,
                elevation: 1,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: primaryColor.withOpacity(0.1),
                    child: Icon(Icons.menu_book_rounded, color: primaryColor),
                  ),
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(desc),
                  trailing: Icon(Icons.chevron_right_rounded, color: primaryColor),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => MateriaDetailScreen(subject: subject, isTeacher: false),
                      ),
                    ).then((_) => _loadActiveDashboardData());
                  },
                ),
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

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Mostrar todos los cursos (cobertura)',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              Switch(
                value: _showAllCoursesCoverage,
                onChanged: (val) {
                  setState(() {
                    _showAllCoursesCoverage = val;
                  });
                },
                activeColor: primary,
              ),
            ],
          ),
        ),
        Expanded(
          child: filteredCourses.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Text(
                      'No tienes cursos asignados. Activa "Mostrar todos" para ver la lista completa.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filteredCourses.length,
                  itemBuilder: (context, index) {
                    final course = filteredCourses[index];
                    final courseId = course['id'];
                    final courseName = course['nombre'] ?? 'Curso';
                    final studentsInCourse = _preceptorStudents.where((s) => s['course_id'] == courseId).toList();
                    
                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.only(bottom: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ExpansionTile(
                        title: Text(courseName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        subtitle: Text('Turno: ${course['turno'] ?? ''} - ${studentsInCourse.length} alumnos'),
                        leading: CircleAvatar(
                          backgroundColor: primary.withOpacity(0.1),
                          child: Icon(Icons.class_, color: primary),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () => _showTakeAttendanceModal(courseId, courseName, primary),
                                  icon: const Icon(Icons.how_to_reg, size: 16),
                                  label: const Text('Asistencia', style: TextStyle(fontSize: 12)),
                                  style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white),
                                ),
                                ElevatedButton.icon(
                                  onPressed: () => _showLoadGradesModal(courseId, courseName, primary),
                                  icon: const Icon(Icons.grade, size: 16),
                                  label: const Text('Notas', style: TextStyle(fontSize: 12)),
                                  style: ElevatedButton.styleFrom(backgroundColor: secondary, foregroundColor: Colors.white),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _showCourseCalendarModal(courseName, primary),
                                  icon: const Icon(Icons.calendar_month, size: 16),
                                  label: const Text('Calendario', style: TextStyle(fontSize: 12)),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _showManageStudentsModal(courseName, primary),
                                  icon: const Icon(Icons.group_add, size: 16),
                                  label: const Text('Alumnos', style: TextStyle(fontSize: 12)),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _showWorkshopGroupsModal(courseName, primary),
                                  icon: const Icon(Icons.handyman_rounded, size: 16),
                                  label: const Text('Taller', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            ),
                          ),
                          const Divider(),
                          ...studentsInCourse.map((student) {
                            final bool hasAlert = student['consecutive_absences'] >= 6;
                            return ListTile(
                              title: Text(student['name']),
                              subtitle: Text('Faltas totales: ${student['absences']} | Consecutivas: ${student['consecutive_absences']}'),
                              trailing: hasAlert
                                  ? Tooltip(
                                      message: '¡Alerta! 6 o más inasistencias consecutivas.',
                                      child: Icon(Icons.warning, color: Colors.red[700], size: 28),
                                    )
                                  : const Icon(Icons.check_circle_outline, color: Colors.green),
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
              padding: const EdgeInsets.all(16.0),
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
                              return ListTile(
                                title: Text(student['name']),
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              padding: const EdgeInsets.all(16.0),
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
              padding: const EdgeInsets.all(16.0),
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return FractionallySizedBox(
              heightFactor: 0.85,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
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
                    SizedBox(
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
                          
                          try {
                            await ApiClient.postSchoolData(
                              apiUrl,
                              '/asistencias/lote',
                              {
                                'fecha': todayStr,
                                'turno': selectedShift,
                                'items': items
                              },
                              token
                            );
                            Navigator.pop(context);
                            _loadActiveDashboardData();
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Asistencia del turno $selectedShift guardada con éxito.')));
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al guardar asistencia: $e'), backgroundColor: Colors.redAccent));
                          }
                        },
                        child: const Text('Guardar Asistencia'),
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
    String selectedPeriod = '1er Trimestre';
    String selectedSubject = 'Matemática';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return FractionallySizedBox(
              heightFactor: 0.8,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Text('Cargar Notas - $courseName', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            decoration: const InputDecoration(labelText: 'Período', border: OutlineInputBorder()),
                            value: selectedPeriod,
                            items: ['1er Trimestre', '2do Trimestre', '3er Trimestre', 'Taller'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                            onChanged: (v) => setModalState(() => selectedPeriod = v!),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            decoration: const InputDecoration(labelText: 'Materia', border: OutlineInputBorder()),
                            value: selectedSubject,
                            items: ['Matemática', 'Prácticas del Lenguaje', 'Taller 1'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                            onChanged: (v) => setModalState(() => selectedSubject = v!),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: Center(
                        child: Text('Seleccione un periodo y materia para cargar notas de los alumnos.', style: TextStyle(color: Colors.grey.shade600)),
                      ),
                    ),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white),
                        onPressed: () {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notas guardadas.')));
                        },
                        child: const Text('Guardar Notas'),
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

  Widget _buildProfesorSubjectsList() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiUrl = auth.currentSchool?.apiUrl ?? '';
    final token = auth.schoolToken ?? '';
    final secondaryColor = auth.getSecondaryColor();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner de bienvenida
          Card(
            color: auth.getPrimaryColor(),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Gestión Docente',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Controla tus cursos, tareas y recursos desde la app.',
                    style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Botones de acción rápida
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.add_task_rounded),
                  label: const Text('Nueva Tarea'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: auth.getPrimaryColor().withOpacity(0.1),
                    foregroundColor: auth.getPrimaryColor(),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => _showCreateTaskDialog(apiUrl, token),
                ),
              ),
              if (_currentTeacherProfile?['tipo'] == 'taller') ...[
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.handyman_rounded),
                    label: const Text('Pedir Pañol'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: secondaryColor.withOpacity(0.15),
                      foregroundColor: secondaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () => _showRequestToolDialog(apiUrl, token),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),

          // Sección de Materias Activas
          const Text(
            'Mis Materias Asignadas',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          if (_fetchedData.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Icon(Icons.menu_book_rounded, size: 48, color: auth.getPrimaryColor().withOpacity(0.5)),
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
            )
          else
            ..._fetchedData.map((subject) {
              final name = subject['nombre'] ?? 'Materia';
              final desc = subject['descripcion'] ?? 'Materia Escolar';
              return Card(
                color: Theme.of(context).cardColor,
                elevation: 1,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: auth.getPrimaryColor().withOpacity(0.1),
                    child: Icon(Icons.menu_book_rounded, color: auth.getPrimaryColor()),
                  ),
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(desc),
                  trailing: Icon(Icons.chevron_right_rounded, color: auth.getPrimaryColor()),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => MateriaDetailScreen(subject: subject, isTeacher: true),
                      ),
                    ).then((_) => _loadActiveDashboardData());
                  },                ),
              );
            }),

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
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            child: TabBar(
              labelColor: primaryColor,
              unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
              indicatorColor: primaryColor,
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
                _buildBibliotecaPrestamosTab(primaryColor, secondary, apiUrl, token),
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
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Nuevo Libro', style: TextStyle(fontSize: 13)),
                  style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                  onPressed: () => _showCrearLibroDialog(apiUrl, token, primaryColor),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.library_add_rounded, size: 16),
                  label: const Text('Agregar Copias', style: TextStyle(fontSize: 13)),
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
                      Icon(Icons.local_library_rounded, size: 48, color: Colors.grey.withOpacity(0.4)),
                      const SizedBox(height: 12),
                      const Text('No hay libros en el catálogo.'),
                      const SizedBox(height: 8),
                      const Text('Usa "Nuevo Libro" para agregar.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _bibliotecaBooks.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final book = _bibliotecaBooks[index];
                    final titulo = book['titulo'] ?? 'Libro';
                    final autor = book['autor'] ?? 'Sin autor';
                    final editorial = book['editorial'] ?? '';
                    final total = book['copias_totales'] ?? 0;
                    final disponibles = book['copias_disponibles'] ?? 0;

                    return Card(
                      color: Theme.of(context).cardColor,
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: primaryColor.withOpacity(0.1),
                          child: Icon(Icons.book_rounded, color: primaryColor),
                        ),
                        title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${autor}${editorial.isNotEmpty ? " · $editorial" : ""}'),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: disponibles > 0 ? Colors.green.withOpacity(0.15) : Colors.red.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Disp: $disponibles',
                                style: TextStyle(
                                  color: disponibles > 0 ? Colors.green : Colors.red,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text('Total: $total', style: const TextStyle(fontSize: 11, color: Colors.grey)),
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

  Widget _buildBibliotecaPrestamosTab(Color primaryColor, Color secondaryColor, String apiUrl, String token) {
    if (_bibliotecaLoans.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.swap_horiz_rounded, size: 48, color: Colors.grey.withOpacity(0.4)),
            const SizedBox(height: 12),
            const Text('No hay préstamos registrados.'),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _bibliotecaLoans.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final loan = _bibliotecaLoans[index];
        final id = loan['id'];
        final titulo = loan['libro_titulo'] ?? 'Libro';
        final userName = loan['user_name'] ?? 'Usuario';
        final devuelto = loan['devuelto'] == true;
        final fechaPrestamo = loan['fecha_prestamo'] ?? '-';

        return Card(
          color: Theme.of(context).cardColor,
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: Icon(
              devuelto ? Icons.check_circle_outline_rounded : Icons.pending_actions_rounded,
              color: devuelto ? Colors.green : secondaryColor,
            ),
            title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('Alumno: $userName\nFecha: $fechaPrestamo'),
            isThreeLine: true,
            trailing: devuelto
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Colors.green.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                    child: const Text('Devuelto', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 10)),
                  )
                : ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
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
                    child: const Text('Devolver'),
                  ),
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
                await ApiClient.postSchoolData(apiUrl, '/biblioteca/libros', {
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
        ? _adminRoles.map((role) {
            final roleId = role['id'] as int;
            final roleName = role['name'] as String? ?? '';
            String label = roleName;
            switch (roleName.toLowerCase()) {
              case 'superadmin': label = 'Super Admin'; break;
              case 'admin': label = 'Administrador'; break;
              case 'profesor': label = 'Docente / Profesor'; break;
              case 'alumno': label = 'Alumno'; break;
              case 'bibliotecario': label = 'Bibliotecario'; break;
              case 'oficina_alumnos': label = 'Oficina de Alumnos'; break;
              case 'panol': label = 'Pañolero'; break;
            }
            return {'id': roleId, 'label': label};
          }).toList()
        : [
            {'id': 1, 'label': 'Super Admin'},
            {'id': 2, 'label': 'Administrador'},
            {'id': 3, 'label': 'Docente / Profesor'},
            {'id': 4, 'label': 'Alumno'},
            {'id': 5, 'label': 'Bibliotecario'},
            {'id': 6, 'label': 'Oficina de Alumnos'},
            {'id': 7, 'label': 'Pañolero'},
          ];
    int selectedRoleId = userMap['role_id'] as int? ?? 
        (systemRoles.any((r) => r['label'] == 'Alumno')
            ? systemRoles.firstWhere((r) => r['label'] == 'Alumno')['id'] as int
            : (systemRoles.isNotEmpty ? systemRoles.first['id'] as int : 4));

    final availableDashboards = [
      {'id': 'profesor', 'label': 'Profesor'},
      {'id': 'panol', 'label': 'Pañolero'},
      {'id': 'biblioteca', 'label': 'Bibliotecario'},
      {'id': 'oficina_alumnos', 'label': 'Of. Alumnos'},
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
              title: const Text('Editar Usuario'),
              content: SingleChildScrollView(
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
    final nombreCtrl = TextEditingController(text: alumno['nombre']);
    final apellidoCtrl = TextEditingController(text: alumno['apellido']);
    final dniCtrl = TextEditingController(text: alumno['dni']);
    final legajoCtrl = TextEditingController(text: alumno['legajo']?.toString() ?? '');
    final folioCtrl = TextEditingController(text: alumno['folio']?.toString() ?? '');
    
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
              title: Text('Legajo: ${alumno['nombre']} ${alumno['apellido']}'),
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


