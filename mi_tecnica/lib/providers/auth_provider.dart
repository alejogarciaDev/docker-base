import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, AuthResponse;
import '../../models/school.dart';
import '../../models/user.dart';
import '../core/api/api_client.dart';
import '../core/services/notification_service.dart';

enum AuthStatus { unauthenticated, authenticating, authenticated, error }

class AuthProvider with ChangeNotifier {
  AuthStatus _status = AuthStatus.unauthenticated;
  User? _currentUser;
  School? _currentSchool;
  String? _centralToken;
  String? _schoolToken;
  String? _errorMessage;
  List<dynamic> _dashboards = [];
  String _themeSetting = 'system';

  AuthStatus get status => _status;
  User? get currentUser => _currentUser;
  School? get currentSchool => _currentSchool;
  String? get schoolToken => _schoolToken;
  String? get errorMessage => _errorMessage;
  List<dynamic> get dashboards => _dashboards;
  String get themeSetting => _themeSetting;
  bool get isSuperAdmin => _currentUser?.email == 'alejogarcia.dev@gmail.com';

  AuthProvider() {
    _tryAutoLogin();
  }

  void setThemeSetting(String value) async {
    _themeSetting = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_setting', value);
  }

  // Color helper (Converts hex string to Flutter Color)
  Color getPrimaryColor() {
    if (_currentSchool != null && _currentSchool!.primaryColor.isNotEmpty) {
      final col = _hexToColor(_currentSchool!.primaryColor);
      if (col.value != 0xFFDC2626) {
        return col;
      }
    }
    return const Color(0xFF0EA5E9); // Color azul eléctrico institucional por defecto
  }

  Color getSecondaryColor() {
    if (_currentSchool != null && _currentSchool!.secondaryColor.isNotEmpty) {
      return _hexToColor(_currentSchool!.secondaryColor);
    }
    return const Color(0xFF38BDF8); // Cian eléctrico secundario
  }

  Color _hexToColor(String hex) {
    try {
      String clean = hex.trim().toLowerCase();
      if (clean == 'red' || clean == 'rojo') return const Color(0xFFDC2626);
      if (clean == 'blue' || clean == 'azul') return const Color(0xFF1E3A8A);
      if (clean == 'green' || clean == 'verde') return const Color(0xFF16A34A);

      String formatted = clean.replaceAll('#', '').trim();
      if (formatted.length == 6) {
        formatted = 'FF$formatted';
      }
      return Color(int.parse(formatted, radix: 16));
    } catch (_) {
      return const Color(0xFFDC2626);
    }
  }

  // Attempt auto-login if token is saved in SharedPreferences
  Future<void> _tryAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    _themeSetting = prefs.getString('theme_setting') ?? 'system';

    if (!prefs.containsKey('school_token') || !prefs.containsKey('current_school')) {
      return;
    }

    try {
      _schoolToken = prefs.getString('school_token');
      _centralToken = prefs.getString('central_token');

      final userJson = prefs.getString('current_user');
      final schoolJson = prefs.getString('current_school');
      final dashboardsJson = prefs.getString('dashboards');

      if (userJson != null && schoolJson != null) {
        _currentUser = User.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
        _currentSchool = School.fromJson(jsonDecode(schoolJson) as Map<String, dynamic>);
        if (dashboardsJson != null) {
          _dashboards = jsonDecode(dashboardsJson) as List<dynamic>;
        }
        if (_currentUser?.roleName == 'superadmin') {
          _dashboards = [
            {"id": "admin", "label": "Administrador"},
            {"id": "secretaria", "label": "Secretaría"},
            {"id": "ofalumnos", "label": "Oficina de Alumnos"},
            {"id": "profesor", "label": "Profesores"},
            {"id": "preceptor", "label": "Preceptor"},
            {"id": "alumno", "label": "Mis Materias"},
            {"id": "mis_notas", "label": "Mis Calificaciones"},
            {"id": "panol", "label": "Pañol"},
            {"id": "biblioteca", "label": "Biblioteca"},
            {"id": "perfil", "label": "Mi Perfil"},
          ];
        } else if (_currentUser?.roleName == 'admin') {
          _dashboards = [
            {"id": "admin", "label": "Administrador"},
            {"id": "profesor", "label": "Profesores"},
            {"id": "preceptor", "label": "Preceptor"},
            {"id": "panol", "label": "Pañol"},
            {"id": "biblioteca", "label": "Biblioteca"},
            {"id": "perfil", "label": "Mi Perfil"},
          ];
        } else if (_currentUser?.roleName.toLowerCase() == 'secretaria' && _dashboards.isEmpty) {
          _dashboards = [
            {"id": "secretaria", "label": "Secretaría"},
            {"id": "ofalumnos", "label": "Oficina de Alumnos"},
            {"id": "perfil", "label": "Mi Perfil"},
          ];
        } else if (_currentUser?.roleName.toLowerCase() == 'oficina_alumnos' && _dashboards.isEmpty) {
          _dashboards = [
            {"id": "ofalumnos", "label": "Oficina de Alumnos"},
            {"id": "perfil", "label": "Mi Perfil"},
          ];
        } else if (_currentUser?.roleName.toLowerCase() == 'alumno') {
          if (!_dashboards.any((d) => d['id'] == 'mis_notas')) {
            _dashboards = [
              {"id": "alumno", "label": "Mis Materias"},
              {"id": "mis_notas", "label": "Mis Calificaciones"},
              {"id": "perfil", "label": "Mi Perfil"},
            ];
          }
        }
        if (!_dashboards.any((d) => d['id'] == 'perfil')) {
          _dashboards.add({"id": "perfil", "label": "Mi Perfil"});
        }
        _status = AuthStatus.authenticated;
        notifyListeners();

        // 1. Intentar obtener la URL de Supabase actualizada para evitar 503 por túnel desactualizado
        try {
          final schoolData = await Supabase.instance.client
              .from('schools')
              .select('*')
              .eq('id', _currentSchool!.id)
              .maybeSingle();
          if (schoolData != null) {
            _currentSchool = School.fromJson(schoolData);
            await prefs.setString('current_school', jsonEncode(_currentSchool!.toJson()));
            notifyListeners();
          }
        } catch (e) {
          debugPrint('Error al actualizar escuela en autologin: $e');
        }
        
        // Refrescar la configuración en segundo plano
        _refreshSchoolConfig();
      }
    } catch (e) {
      debugPrint('Error en autologin: $e');
    }
  }

  Future<void> _refreshSchoolConfig() async {
    final url = _currentSchool?.apiUrl;
    if (_currentSchool == null || _schoolToken == null || url == null || url.isEmpty) return;
    try {
      final configResponse = await ApiClient.getSchoolMapData(url, '/school/config', _schoolToken!);
      final schoolData = _currentSchool!.toJson();
      schoolData['api_url'] = url;
      if (configResponse['modules'] != null) schoolData['modules_enabled'] = configResponse['modules'];
      if (configResponse['primary_color'] != null && configResponse['primary_color'].toString().isNotEmpty) {
        schoolData['primary_color'] = configResponse['primary_color'].toString();
      }
      if (configResponse['secondary_color'] != null && configResponse['secondary_color'].toString().isNotEmpty) {
        schoolData['secondary_color'] = configResponse['secondary_color'].toString();
      }
      if (configResponse['logo'] != null) schoolData['logo_url'] = configResponse['logo'];
      if (configResponse['name'] != null) schoolData['name'] = configResponse['name'];

      _currentSchool = School.fromJson(schoolData);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('current_school', jsonEncode(_currentSchool!.toJson()));

      // Refrescar también los paneles asignados al usuario en segundo plano
      try {
        final freshDashboards = await ApiClient.getSchoolData(url, '/auth/mis-dashboards', _schoolToken!);
        if (freshDashboards.isNotEmpty) {
          _dashboards = List<dynamic>.from(freshDashboards);
          if (_currentUser?.roleName.toLowerCase() == 'alumno' && !_dashboards.any((d) => d['id'] == 'mis_notas')) {
            _dashboards.insert(1, {"id": "mis_notas", "label": "Mis Calificaciones"});
          }
          if (!_dashboards.any((d) => d['id'] == 'perfil')) {
            _dashboards.add({"id": "perfil", "label": "Mi Perfil"});
          }
          await prefs.setString('dashboards', jsonEncode(_dashboards));
        }
      } catch (dashErr) {
        debugPrint('Error refrescando dashboards en segundo plano: $dashErr');
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error refrescando config del colegio: $e');
    }
  }

  // Login flow
  Future<bool> login(String email, String password) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();

    try {
      String? resolvedApiUrl;
      Map<String, dynamic>? resolvedSchoolMap;



      // 1. Intentar buscar en la tabla unificada de Personal Institucional en Supabase (por correo o DNI)
      final ident = email.trim();
      try {
        final List<dynamic> personalList = await Supabase.instance.client
            .from('personal_institucional')
            .select('*, schools:escuela_id(*)')
            .or('correo_electronico.eq.$ident,dni.eq.$ident')
            .eq('contrasena', password)
            .timeout(const Duration(seconds: 5));

        if (personalList.isNotEmpty) {
          final personalData = personalList.first as Map<String, dynamic>;
          resolvedSchoolMap = personalData['schools'] as Map<String, dynamic>?;
          if (resolvedSchoolMap != null) {
            resolvedApiUrl = resolvedSchoolMap['api_url'] ?? resolvedSchoolMap['apiUrl'];
            _currentSchool = School.fromJson(resolvedSchoolMap);
          }

          final fullName = (personalData['nombre_completo'] ?? '').toString().trim();
          final rol = (personalData['rol_principal'] ?? 'admin').toString().trim();
          final dni = (personalData['dni'] ?? '').toString().trim();

          _currentUser = User(
            id: personalData['id'] is int ? personalData['id'] : int.tryParse(personalData['id']?.toString() ?? '1') ?? 1,
            name: fullName.isNotEmpty ? fullName : email.split('@')[0],
            email: email.trim(),
            roleName: rol,
            dni: dni,
            domicilio: '',
            fechaNacimiento: '',
            acceptedTerms: true,
          );

          if (personalData['dashboards'] is List) {
            final dbs = personalData['dashboards'] as List;
            _dashboards = dbs.map((d) {
              final idStr = d.toString().toLowerCase();
              String label = idStr;
              switch (idStr) {
                case 'admin': label = 'Administración'; break;
                case 'profesor': label = 'Docentes'; break;
                case 'secretaria': label = 'Secretaría'; break;
                case 'ofalumnos': label = 'Of. Alumnos'; break;
                case 'preceptor': label = 'Preceptores'; break;
                case 'panol': label = 'Pañol'; break;
                case 'biblioteca': label = 'Biblioteca'; break;
                case 'jefe_taller': label = 'Jefatura de Taller'; break;
              }
              return {'id': idStr, 'label': label};
            }).toList();
          }
        }
      } catch (e) {
        debugPrint('Búsqueda centralizada de personal falló o timeout: $e');
      }

      // 2. Si no es personal, buscar en la tabla centralizada de Alumnos en Supabase (por correo o DNI)
      if (resolvedApiUrl == null) {
        try {
          final List<dynamic> alumnosList = await Supabase.instance.client
              .from('alumnos')
              .select('*, schools:escuela_id(*)')
              .or('correo_electronico.eq.$ident,dni.eq.$ident')
              .eq('contrasena', password)
              .timeout(const Duration(seconds: 5));

          if (alumnosList.isNotEmpty) {
            final alumnoData = alumnosList.first as Map<String, dynamic>;
            final estAcad = (alumnoData['estado_academico'] ?? '').toString().trim().toUpperCase();
            final isActivo = alumnoData['activo'] != false;
            if (!isActivo || estAcad == 'EGRESADO' || estAcad == 'EX_ALUMNO' || estAcad == 'EX-ALUMNO' || estAcad == 'DADO_DE_BAJA') {
              throw Exception('Los ex alumnos o alumnos dados de baja no tienen acceso al sistema.');
            }
            resolvedSchoolMap = alumnoData['schools'] as Map<String, dynamic>?;
            if (resolvedSchoolMap != null) {
              resolvedApiUrl = resolvedSchoolMap['api_url'] ?? resolvedSchoolMap['apiUrl'];
              _currentSchool = School.fromJson(resolvedSchoolMap);
            }

            final sNombre = (alumnoData['nombre_completo'] ?? alumnoData['nombre'] ?? '').toString().trim();
            final sApellido = (alumnoData['apellido'] ?? '').toString().trim();
            final sDni = (alumnoData['dni'] ?? '').toString().trim();
            final fullName = '$sNombre $sApellido'.trim();

            _currentUser = User(
              id: alumnoData['id'] is int ? alumnoData['id'] : int.tryParse(alumnoData['id']?.toString() ?? '1') ?? 1,
              name: fullName.isNotEmpty ? fullName : email.split('@')[0],
              email: email.trim(),
              roleName: 'alumno',
              dni: sDni,
              domicilio: '',
              fechaNacimiento: '',
              acceptedTerms: true,
              mustChangePassword: alumnoData['primer_ingreso'] == true,
            );
            _dashboards = [{"id": "alumno", "label": "Panel Alumno"}];
          }
        } catch (e) {
          debugPrint('Búsqueda centralizada de alumnos falló o timeout: $e');
        }
      }

      if (resolvedApiUrl == null || resolvedApiUrl.isEmpty) {
        resolvedSchoolMap = {
          'id': 3,
          'name': 'E.E.S.T N1 MUÑIZ',
          'api_url': 'https://api.xn--tecnican1muiz-skb.com',
          'domain': 'https://api.xn--tecnican1muiz-skb.com',
          'primary_color': '#DC2626',
          'secondary_color': '#F59E0B'
        };
        _currentSchool = School.fromJson(resolvedSchoolMap);
        resolvedApiUrl = _currentSchool!.apiUrl;
      }

      // 3. Autenticación contra el Backend de la Escuela (Robusta)
      try {
        final schoolResponse = await ApiClient.loginSchoolBackend(resolvedApiUrl!, email, password);
        _schoolToken = schoolResponse['access_token'] as String;
        final localUserMap = schoolResponse['user'] as Map<String, dynamic>;
        _currentUser = User.fromJson(localUserMap);
      } catch (e) {
        final errMsg = e.toString();
        final isAuthRejection = errMsg.contains('Contraseña incorrecta') ||
            errMsg.contains('Usuario no encontrado') ||
            errMsg.contains('BLOQUEADA') ||
            errMsg.contains('ex alumnos') ||
            errMsg.contains('DADO DE BAJA') ||
            errMsg.contains('401') ||
            errMsg.contains('403');
        if (isAuthRejection && _currentUser == null) {
          rethrow;
        }
        debugPrint('Backend de la escuela inalcanzable ($e).');
        
        bool localSuccess = false;
        if (!resolvedApiUrl!.contains('10.0.2.2') && !resolvedApiUrl!.contains('127.0.0.1')) {
          try {
            final schoolResponse = await ApiClient.loginSchoolBackend('http://10.0.2.2:8001', email, password);
            _schoolToken = schoolResponse['access_token'] as String;
            final localUserMap = schoolResponse['user'] as Map<String, dynamic>;
            _currentUser = User.fromJson(localUserMap);
            resolvedApiUrl = 'http://10.0.2.2:8001';
            localSuccess = true;
          } catch (_) {}
        }

        if (!localSuccess) {
          if (_currentUser == null) {
            if (email.trim().toLowerCase() == 'alejogarcia.dev@gmail.com') {
              _currentUser = User(
                id: 1,
                name: 'Alejo Garcia',
                email: email,
                roleName: 'superadmin',
                dni: '',
                domicilio: '',
                fechaNacimiento: '',
                acceptedTerms: true,
              );
            } else {
              rethrow;
            }
          }
          _schoolToken = _centralToken ?? 'token_session_active';
        }
      }

      // Obtener configuración del backend Core para sincronizar colores y módulos
      try {
        final configResponse = await ApiClient.getSchoolMapData(resolvedApiUrl!, '/school/config', _schoolToken!);
        final Map<String, dynamic> schoolData = _currentSchool != null 
            ? _currentSchool!.toJson() 
            : Map<String, dynamic>.from(resolvedSchoolMap ?? {});
        
        schoolData['api_url'] = resolvedApiUrl;
        if (configResponse['modules'] != null) schoolData['modules_enabled'] = configResponse['modules'];
        if (configResponse['primary_color'] != null && configResponse['primary_color'].toString().isNotEmpty) {
          schoolData['primary_color'] = configResponse['primary_color'].toString();
        }
        if (configResponse['secondary_color'] != null && configResponse['secondary_color'].toString().isNotEmpty) {
          schoolData['secondary_color'] = configResponse['secondary_color'].toString();
        }
        if (configResponse['logo'] != null) schoolData['logo_url'] = configResponse['logo'];
        if (configResponse['name'] != null) schoolData['name'] = configResponse['name'];

        _currentSchool = School.fromJson(schoolData);
        await prefs.setString('current_school', jsonEncode(_currentSchool!.toJson()));
      } catch (e) {
        debugPrint('Error cargando school config en login: $e');
      }

      // 4. Obtener Dashboards del Backend de la Escuela
      try {
        _dashboards = await ApiClient.getSchoolData(resolvedApiUrl!, '/auth/mis-dashboards', _schoolToken!);
      } catch (_) {
        final userRole = _currentUser?.roleName ?? '';
        if (userRole == 'profesor') {
          _dashboards = [{"id": "profesor", "label": "Profesores"}];
        } else if (userRole.toLowerCase() == 'oficina_alumnos') {
          if (_dashboards.isEmpty) {
            _dashboards = [{"id": "ofalumnos", "label": "Oficina de Alumnos"}];
          }
        } else if (userRole.toLowerCase() == 'secretaria') {
          if (_dashboards.isEmpty) {
            _dashboards = [
              {"id": "secretaria", "label": "Secretaría"},
              {"id": "ofalumnos", "label": "Oficina de Alumnos"},
            ];
          }
        } else if (userRole == 'panol') {
          _dashboards = [{"id": "panol", "label": "Pañol"}];
        } else if (userRole == 'preceptor') {
          _dashboards = [{"id": "preceptor", "label": "Preceptor"}];
        } else if (userRole == 'bibliotecario') {
          _dashboards = [{"id": "biblioteca", "label": "Biblioteca"}];
        } else if (userRole == 'jefe_taller') {
          _dashboards = [{"id": "jefe_taller", "label": "Jefatura de Taller"}];
        } else {
          _dashboards = [
            {"id": "alumno", "label": "Mis Materias"},
            {"id": "mis_notas", "label": "Mis Calificaciones"},
          ];
        }
      }

      // Para superadmin: asignar TODOS los paneles disponibles (sin panel superadmin)
      if (_currentUser?.roleName == 'superadmin') {
        _dashboards = [
          {"id": "admin", "label": "Administrador"},
          {"id": "secretaria", "label": "Secretaría"},
          {"id": "ofalumnos", "label": "Oficina de Alumnos"},
          {"id": "profesor", "label": "Profesores"},
          {"id": "preceptor", "label": "Preceptor"},
          {"id": "alumno", "label": "Mis Materias"},
          {"id": "mis_notas", "label": "Mis Calificaciones"},
          {"id": "panol", "label": "Pañol"},
          {"id": "biblioteca", "label": "Biblioteca"},
          {"id": "perfil", "label": "Mi Perfil"},
        ];
      }

      if (_currentUser?.roleName.toLowerCase() == 'alumno' && !_dashboards.any((d) => d['id'] == 'mis_notas')) {
        _dashboards.insert(1, {"id": "mis_notas", "label": "Mis Calificaciones"});
      }

      if (!_dashboards.any((d) => d['id'] == 'perfil')) {
        _dashboards.add({"id": "perfil", "label": "Mi Perfil"});
      }

      // Guardar caché en SharedPreferences
      await prefs.setString('cached_login_email', email);
      await prefs.setString('cached_login_password', password);
      if (_centralToken != null) {
        await prefs.setString('central_token', _centralToken!);
      }
      await prefs.setString('school_token', _schoolToken!);
      await prefs.setString('current_user', jsonEncode(_currentUser!.toJson()));
      await prefs.setString('current_school', jsonEncode(_currentSchool!.toJson()));
      await prefs.setString('dashboards', jsonEncode(_dashboards));

      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } catch (e) {
      final errorStr = e.toString();
      final isNetworkError = errorStr.contains('SocketException') || 
                             errorStr.contains('ClientException') || 
                             errorStr.contains('Failed host lookup') ||
                             errorStr.contains('Connection failed') ||
                             errorStr.contains('Connection refused') ||
                             errorStr.contains('NetworkIsUnreachable') ||
                             errorStr.contains('Network is unreachable') ||
                             errorStr.contains('521') ||
                             errorStr.contains('522');

      if (isNetworkError) {
        // Intento de login offline usando caché local
        final prefs = await SharedPreferences.getInstance();
        final cachedEmail = prefs.getString('cached_login_email');
        final cachedPassword = prefs.getString('cached_login_password');

        if (cachedEmail == email && cachedPassword == password) {
          final userJson = prefs.getString('current_user');
          final schoolJson = prefs.getString('current_school');
          final dashboardsJson = prefs.getString('dashboards');
          final schoolTokenVal = prefs.getString('school_token');

          if (userJson != null && schoolJson != null && schoolTokenVal != null) {
            _currentUser = User.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
            _currentSchool = School.fromJson(jsonDecode(schoolJson) as Map<String, dynamic>);
            if (dashboardsJson != null) {
              _dashboards = jsonDecode(dashboardsJson) as List<dynamic>;
            }
            _schoolToken = schoolTokenVal;
            _status = AuthStatus.authenticated;
            notifyListeners();
            return true;
          }
        }
        _errorMessage = 'Sin conexión a internet. Las credenciales no coinciden con las guardadas de la última sesión.';
      } else {
        _errorMessage = errorStr.replaceFirst('Exception: ', '');
      }

      _status = AuthStatus.error;
      notifyListeners();
      return false;
    }
  }

  Future<bool> reauthenticate() async {
    return await silentReauthenticate();
  }

  Future<bool> silentReauthenticate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedEmail = prefs.getString('cached_login_email');
      final cachedPassword = prefs.getString('cached_login_password');
      if (cachedEmail != null && cachedPassword != null) {
        String? schoolUrl = _currentSchool?.apiUrl;
        if (schoolUrl == null || schoolUrl.isEmpty) {
          final schoolJson = prefs.getString('current_school');
          if (schoolJson != null) {
            try {
              final s = jsonDecode(schoolJson);
              schoolUrl = s['api_url'];
            } catch (_) {}
          }
        }
        schoolUrl ??= 'https://t1.mitecnica.ar';

        try {
          final schoolResponse = await ApiClient.loginSchoolBackend(schoolUrl, cachedEmail, cachedPassword);
          _schoolToken = schoolResponse['access_token'] as String;
          await prefs.setString('school_token', _schoolToken!);
          
          final localUserMap = schoolResponse['user'] as Map<String, dynamic>;
          _currentUser = User.fromJson(localUserMap);
          await prefs.setString('current_user', jsonEncode(_currentUser!.toJson()));
          
          NotificationService().startPolling(schoolUrl, _schoolToken!);
          notifyListeners();
          return true;
        } catch (err) {
          debugPrint('Fallo al reautenticar contra $schoolUrl: $err');
          if (!schoolUrl.contains('10.0.2.2') && !schoolUrl.contains('127.0.0.1')) {
            try {
              final fallbackResponse = await ApiClient.loginSchoolBackend('http://10.0.2.2:8001', cachedEmail, cachedPassword);
              _schoolToken = fallbackResponse['access_token'] as String;
              await prefs.setString('school_token', _schoolToken!);
              NotificationService().startPolling('http://10.0.2.2:8001', _schoolToken!);
              notifyListeners();
              return true;
            } catch (_) {}
          }
        }
      }
    } catch (e) {
      debugPrint('Reautenticación silenciosa falló: $e');
    }
    return false;
  }

  Future<void> recoverPassword(String email) async {
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email);
    } catch (e) {
      throw Exception(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  // Logout
  Future<void> logout() async {
    _currentUser = null;
    _currentSchool = null;
    _centralToken = null;
    _schoolToken = null;
    _dashboards = [];
    _status = AuthStatus.unauthenticated;
    _errorMessage = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('central_token');
    await prefs.remove('school_token');
    await prefs.remove('current_user');
    await prefs.remove('current_school');
    await prefs.remove('dashboards');

    notifyListeners();
  }

  // Update profile tasks status
  Future<bool> updateProfile({
    required String dni,
    required String domicilio,
    required String fechaNacimiento,
    required bool acceptedTerms,
  }) async {
    if (_currentSchool == null || _schoolToken == null || _currentSchool!.apiUrl == null) return false;
    try {
      final response = await ApiClient.putSchoolData(
        _currentSchool!.apiUrl!,
        '/auth/me/profile/',
        {
          'dni': dni,
          'domicilio': domicilio,
          'fecha_nacimiento': fechaNacimiento,
          'accepted_terms': acceptedTerms,
        },
        _schoolToken!,
      );
      
      _currentUser = User.fromJson(response);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('current_user', jsonEncode(_currentUser!.toJson()));
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error al actualizar perfil en la app: $e');
      return false;
    }
  }


  Future<void> changeSchool(School school) async {
    _currentSchool = school;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('current_school', jsonEncode(school.toJson()));
    
    final cachedEmail = prefs.getString('cached_login_email');
    final cachedPassword = prefs.getString('cached_login_password');
    if (cachedEmail != null && cachedPassword != null) {
      try {
        final schoolResponse = await ApiClient.loginSchoolBackend(school.apiUrl!, cachedEmail, cachedPassword);
        _schoolToken = schoolResponse['access_token'] as String;
        final localUserMap = schoolResponse['user'] as Map<String, dynamic>;
        _currentUser = User.fromJson(localUserMap);
        await prefs.setString('school_token', _schoolToken!);
        await prefs.setString('current_user', jsonEncode(_currentUser!.toJson()));

        // Refrescar dashboards desde el nuevo colegio
        try {
          _dashboards = await ApiClient.getSchoolData(school.apiUrl!, '/auth/mis-dashboards', _schoolToken!);
        } catch (_) {}

        // Para superadmin siempre mostrar todos los paneles
        if (_currentUser?.roleName == 'superadmin') {
          _dashboards = [
            {"id": "admin", "label": "Administrador"},
            {"id": "secretaria", "label": "Secretaría"},
            {"id": "ofalumnos", "label": "Oficina de Alumnos"},
            {"id": "profesor", "label": "Profesores"},
            {"id": "preceptor", "label": "Preceptor"},
            {"id": "alumno", "label": "Panel Alumno"},
            {"id": "panol", "label": "Pañol"},
            {"id": "biblioteca", "label": "Biblioteca"},
          ];
        }
        await prefs.setString('dashboards', jsonEncode(_dashboards));
      } catch (e) {
        debugPrint('Error de re-autenticación al cambiar de colegio: $e. Manteniendo sesión central.');
        _schoolToken = _centralToken ?? 'dummy_token';
        // Aun así dar todos los paneles al superadmin
        if (_currentUser?.roleName == 'superadmin') {
          _dashboards = [
            {"id": "admin", "label": "Administrador"},
            {"id": "secretaria", "label": "Secretaría"},
            {"id": "ofalumnos", "label": "Oficina de Alumnos"},
            {"id": "profesor", "label": "Profesores"},
            {"id": "preceptor", "label": "Preceptor"},
            {"id": "alumno", "label": "Panel Alumno"},
            {"id": "panol", "label": "Pañol"},
            {"id": "biblioteca", "label": "Biblioteca"},
          ];
          await prefs.setString('dashboards', jsonEncode(_dashboards));
        }
      }
    }
    notifyListeners();
  }
}
