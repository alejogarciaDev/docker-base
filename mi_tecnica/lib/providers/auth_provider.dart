import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, AuthResponse;
import '../../models/school.dart';
import '../../models/user.dart';
import '../core/api/api_client.dart';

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
    if (_currentSchool != null) {
      return _hexToColor(_currentSchool!.primaryColor);
    }
    return const Color(0xFF1E3A8A); // Fallback Indigo/Blue
  }

  Color getSecondaryColor() {
    if (_currentSchool != null) {
      return _hexToColor(_currentSchool!.secondaryColor);
    }
    return const Color(0xFFF59E0B); // Fallback Amber
  }

  Color _hexToColor(String hex) {
    String formatted = hex.replaceAll('#', '');
    if (formatted.length == 6) {
      formatted = 'FF$formatted';
    }
    return Color(int.parse(formatted, radix: 16));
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
        if (_currentUser?.email == 'alejogarcia.dev@gmail.com') {
          final hasSuper = _dashboards.any((d) => d['id'] == 'superadmin');
          if (!hasSuper) {
            _dashboards = [
              {"id": "superadmin", "label": "Super Admin"},
              ..._dashboards,
            ];
          }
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
            final updatedSchool = School.fromJson(schoolData);
            if (updatedSchool.apiUrl != null && updatedSchool.apiUrl != _currentSchool!.apiUrl) {
              final newSchoolData = _currentSchool!.toJson();
              newSchoolData['api_url'] = updatedSchool.apiUrl;
              _currentSchool = School.fromJson(newSchoolData);
              await prefs.setString('current_school', jsonEncode(_currentSchool!.toJson()));
              
              // Sincronizar el token local si cambió la URL del backend
              _schoolToken = prefs.getString('school_token');
              
              notifyListeners();
            }
          }
        } catch (e) {
          debugPrint('Error al actualizar url de escuela en autologin (esperado en modo offline): $e');
        }
        
        // Refrescar la configuración en segundo plano
        _refreshSchoolConfig();
      }
    } catch (e) {
      debugPrint('Error en autologin: $e');
      // No forzamos logout para permitir funcionamiento offline
    }
  }

  Future<void> _refreshSchoolConfig() async {
    if (_currentSchool == null || _schoolToken == null || _currentSchool!.apiUrl == null) return;
    try {
      final configResponse = await ApiClient.getSchoolMapData(_currentSchool!.apiUrl!, '/school/config', _schoolToken!);
      final schoolData = _currentSchool!.toJson();
      schoolData['modules'] = configResponse['modules'];
      schoolData['primary_color'] = configResponse['primary_color'];
      schoolData['secondary_color'] = configResponse['secondary_color'];
      schoolData['logo'] = configResponse['logo'];
      schoolData['name'] = configResponse['name'] ?? _currentSchool!.name;
      
      _currentSchool = School.fromJson(schoolData);
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('current_school', jsonEncode(_currentSchool!.toJson()));
      notifyListeners();
    } catch (_) {
      // Falla silenciosa para mantener los valores cacheados si no hay internet
    }
  }

  // Login flow
  Future<bool> login(String email, String password) async {
    _status = AuthStatus.authenticating;
    _errorMessage = null;
    notifyListeners();

    try {
      String? resolvedApiUrl;
      Map<String, dynamic>? resolvedSchoolMap;

      // 1. Intentar buscar en la tabla centralizada de alumnos en Supabase
      try {
        final List<dynamic> alumnosList = await Supabase.instance.client
            .from('alumnos')
            .select('*, schools:escuela_id(*)')
            .eq('correo_electronico', email)
            .eq('contrasena', password);
        
        if (alumnosList.isNotEmpty) {
          final alumnoData = alumnosList.first as Map<String, dynamic>;
          resolvedSchoolMap = alumnoData['schools'] as Map<String, dynamic>?;
          if (resolvedSchoolMap != null) {
            resolvedApiUrl = resolvedSchoolMap['api_url'] ?? resolvedSchoolMap['apiUrl'];
            _currentSchool = School.fromJson(resolvedSchoolMap);
          }
        }
      } catch (e) {
        debugPrint('Búsqueda centralizada de alumnos falló o tabla no existe: $e');
      }

      // 2. Si no es un alumno centralizado, fallback al flujo de perfiles estándar
      if (resolvedApiUrl == null) {
        final AuthResponse response = await Supabase.instance.client.auth.signInWithPassword(
          email: email,
          password: password,
        );

        final user = response.user;
        if (user == null) {
          throw Exception('No se pudo autenticar con Supabase');
        }

        _centralToken = response.session?.accessToken;

        final profileData = await Supabase.instance.client
            .from('profiles')
            .select('*, schools:school_id(*)')
            .eq('id', user.id)
            .maybeSingle();

        if (profileData == null) {
          throw Exception('No se encontró el perfil del usuario en la base de datos de Supabase.');
        }

        resolvedSchoolMap = profileData['schools'] as Map<String, dynamic>?;
        if (resolvedSchoolMap == null) {
          throw Exception('El usuario no está asignado a ninguna escuela activa.');
        }

        final school = School.fromJson(resolvedSchoolMap);
        _currentSchool = school;
        resolvedApiUrl = school.apiUrl;
      }

      if (resolvedApiUrl == null || resolvedApiUrl.isEmpty) {
        throw Exception('La escuela no tiene una URL de API válida configurada.');
      }

      // 3. Autenticación contra el Backend de la Escuela
      final schoolResponse = await ApiClient.loginSchoolBackend(resolvedApiUrl, email, password);
      
      _schoolToken = schoolResponse['access_token'] as String;
      final localUserMap = schoolResponse['user'] as Map<String, dynamic>;

      _currentUser = User.fromJson(localUserMap);

      // Obtener configuración del backend Core para sincronizar colores y módulos
      try {
        final configResponse = await ApiClient.getSchoolMapData(resolvedApiUrl, '/school/config', _schoolToken!);
        final schoolData = Map<String, dynamic>.from(resolvedSchoolMap ?? {});
        schoolData['modules'] = configResponse['modules'];
        schoolData['primary_color'] = configResponse['primary_color'];
        schoolData['secondary_color'] = configResponse['secondary_color'];
        schoolData['logo'] = configResponse['logo'];
        schoolData['name'] = configResponse['name'] ?? _currentSchool!.name;
        _currentSchool = School.fromJson(schoolData);
      } catch (_) {}

      // 4. Obtener Dashboards del Backend de la Escuela
      try {
        _dashboards = await ApiClient.getSchoolData(resolvedApiUrl, '/auth/mis-dashboards', _schoolToken!);
      } catch (_) {
        _dashboards = [
          {"id": "alumno", "label": "Panel Alumno"},
          {"id": "profesor", "label": "Panel Profesor"},
          {"id": "panol", "label": "Panel Pañol"},
        ];
      }

      if (email == 'alejogarcia.dev@gmail.com') {
        final hasSuper = _dashboards.any((d) => d['id'] == 'superadmin');
        if (!hasSuper) {
          _dashboards = [
            {"id": "superadmin", "label": "Super Admin"},
            ..._dashboards,
          ];
        }
      }

      // Guardar caché en SharedPreferences
      final prefs = await SharedPreferences.getInstance();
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
}
