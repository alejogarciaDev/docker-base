import 'dart:convert';
import 'dart:io' show Platform;
import 'package:http/http.dart' as http;

class ApiClient {
  static const String centralRegistryBaseUrl = 'https://8926806048f8b8.lhr.life';

  static String formatUrl(String url) {
    try {
      if (Platform.isAndroid) {
        return url.replaceAll('localhost', '10.0.2.2').replaceAll('127.0.0.1', '10.0.2.2');
      }
    } catch (_) {
      // Platform check may fail on web, fallback
    }
    return url;
  }

  // Central Registry Login
  static Future<Map<String, dynamic>> loginCentral(String email, String password) async {
    final url = Uri.parse('${formatUrl(centralRegistryBaseUrl)}/api/v1/schools/auth/login-central');
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'bypass-tunnel-reminder': 'true',
      },
      body: jsonEncode({
        'email': email,
        'password': password,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Error al iniciar sesión en el registro central');
    }
  }

  // School Backend Login (to get local token)
  static Future<Map<String, dynamic>> loginSchoolBackend(String apiBaseUrl, String email, String password) async {
    final url = Uri.parse('${formatUrl(apiBaseUrl)}/auth/login');
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'bypass-tunnel-reminder': 'true',
      },
      body: jsonEncode({
        'email': email,
        'password': password,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Error al iniciar sesión en la escuela');
    }
  }

  // Get dynamic data from School Backend (e.g. loans, tasks)
  static Future<List<dynamic>> getSchoolData(String apiBaseUrl, String endpoint, String token) async {
    final url = Uri.parse('${formatUrl(apiBaseUrl)}$endpoint');
    final response = await http.get(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        'bypass-tunnel-reminder': 'true',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    } else {
      throw Exception('Error al obtener datos: ${response.statusCode}');
    }
  }

  // Get dynamic object data from School Backend (e.g. config)
  static Future<Map<String, dynamic>> getSchoolMapData(String apiBaseUrl, String endpoint, String token) async {
    final url = Uri.parse('${formatUrl(apiBaseUrl)}$endpoint');
    final response = await http.get(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        'bypass-tunnel-reminder': 'true',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Error al obtener datos: ${response.statusCode}');
    }
  }

  // Post dynamic data to School Backend
  static Future<Map<String, dynamic>> postSchoolData(
      String apiBaseUrl, String endpoint, Map<String, dynamic> body, String token) async {
    final url = Uri.parse('${formatUrl(apiBaseUrl)}$endpoint');
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        'bypass-tunnel-reminder': 'true',
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final detail = jsonDecode(response.body)['detail'] ?? 'Error desconocido';
      throw Exception(detail);
    }
  }

  // Put dynamic data to School Backend (update)
  static Future<Map<String, dynamic>> putSchoolData(
      String apiBaseUrl, String endpoint, Map<String, dynamic> body, String token) async {
    final url = Uri.parse('${formatUrl(apiBaseUrl)}$endpoint');
    final response = await http.put(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        'bypass-tunnel-reminder': 'true',
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final detail = jsonDecode(response.body)['detail'] ?? 'Error desconocido';
      throw Exception(detail);
    }
  }

  // Delete dynamic data from School Backend
  static Future<Map<String, dynamic>> deleteSchoolData(
      String apiBaseUrl, String endpoint, String token) async {
    final url = Uri.parse('${formatUrl(apiBaseUrl)}$endpoint');
    final response = await http.delete(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        'bypass-tunnel-reminder': 'true',
      },
    );

    if (response.statusCode == 200 || response.statusCode == 204) {
      if (response.body.isEmpty) return {};
      try {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        return {};
      }
    } else {
      final detail = jsonDecode(response.body)['detail'] ?? 'Error desconocido';
      throw Exception(detail);
    }
  }
}
