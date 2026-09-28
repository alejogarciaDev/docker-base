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
    ).timeout(const Duration(seconds: 4));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Error al iniciar sesión en la escuela');
    }
  }

  static String? _getLocationHeader(Map<String, String> headers) {
    for (var entry in headers.entries) {
      if (entry.key.toLowerCase() == 'location') {
        return entry.value;
      }
    }
    return null;
  }

  // Helper for requests with automatic 301/302/307/308 redirect handling
  static Future<http.Response> _sendRequestWithRedirect(
    String apiBaseUrl,
    String endpoint,
    Future<http.Response> Function(Uri targetUrl) reqFn,
  ) async {
    final formattedBase = formatUrl(apiBaseUrl);
    Uri currentUrl = Uri.parse('$formattedBase$endpoint');
    var response = await reqFn(currentUrl);

    int redirectCount = 0;
    while ((response.statusCode >= 300 && response.statusCode < 400) && redirectCount < 3) {
      final location = _getLocationHeader(response.headers);
      if (location == null || location.isEmpty) break;

      Uri redirectUrl;
      if (location.startsWith('http')) {
        redirectUrl = Uri.parse(location);
      } else {
        final baseUri = Uri.parse(formattedBase);
        redirectUrl = baseUri.resolve(location);
      }

      response = await reqFn(redirectUrl);
      redirectCount++;
    }
    return response;
  }

  // Get dynamic data from School Backend (e.g. loans, tasks)
  static Future<List<dynamic>> getSchoolData(String apiBaseUrl, String endpoint, String token) async {
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
      'bypass-tunnel-reminder': 'true',
    };

    final response = await _sendRequestWithRedirect(
      apiBaseUrl,
      endpoint,
      (targetUrl) => http.get(targetUrl, headers: headers).timeout(const Duration(seconds: 5)),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final bodyStr = response.body.trim();
      if (bodyStr.isEmpty) return [];
      try {
        final decoded = jsonDecode(bodyStr);
        if (decoded is List) return decoded;
        if (decoded is Map && decoded.containsKey('items') && decoded['items'] is List) {
          return decoded['items'] as List<dynamic>;
        }
        return [];
      } catch (_) {
        return [];
      }
    } else {
      throw Exception('Error al obtener datos: ${response.statusCode}');
    }
  }

  // Get dynamic object data from School Backend (e.g. config)
  static Future<Map<String, dynamic>> getSchoolMapData(String apiBaseUrl, String endpoint, String token) async {
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
      'bypass-tunnel-reminder': 'true',
    };

    final response = await _sendRequestWithRedirect(
      apiBaseUrl,
      endpoint,
      (targetUrl) => http.get(targetUrl, headers: headers).timeout(const Duration(seconds: 5)),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final bodyStr = response.body.trim();
      if (bodyStr.isEmpty) return {};
      try {
        return jsonDecode(bodyStr) as Map<String, dynamic>;
      } catch (_) {
        return {};
      }
    } else {
      throw Exception('Error al obtener datos: ${response.statusCode}');
    }
  }

  // Post dynamic data to School Backend (with 307 redirect support)
  static Future<Map<String, dynamic>> postSchoolData(
      String apiBaseUrl, String endpoint, Map<String, dynamic> body, String token) async {
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
      'bypass-tunnel-reminder': 'true',
    };
    final jsonBody = jsonEncode(body);

    final response = await _sendRequestWithRedirect(
      apiBaseUrl,
      endpoint,
      (targetUrl) => http.post(targetUrl, headers: headers, body: jsonBody).timeout(const Duration(seconds: 5)),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final bodyStr = response.body.trim();
      if (bodyStr.isEmpty) return {'status': 'ok'};
      try {
        return jsonDecode(bodyStr) as Map<String, dynamic>;
      } catch (_) {
        return {'status': 'ok'};
      }
    } else {
      String detail = 'Error (${response.statusCode})';
      final bodyStr = response.body.trim();
      if (bodyStr.isNotEmpty) {
        try {
          final decoded = jsonDecode(bodyStr);
          if (decoded is Map && decoded.containsKey('detail')) {
            detail = decoded['detail'].toString();
          }
        } catch (_) {}
      }
      throw Exception(detail);
    }
  }

  // Put dynamic data to School Backend (update)
  static Future<Map<String, dynamic>> putSchoolData(
      String apiBaseUrl, String endpoint, Map<String, dynamic> body, String token) async {
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
      'bypass-tunnel-reminder': 'true',
    };
    final jsonBody = jsonEncode(body);

    final response = await _sendRequestWithRedirect(
      apiBaseUrl,
      endpoint,
      (targetUrl) => http.put(targetUrl, headers: headers, body: jsonBody).timeout(const Duration(seconds: 5)),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final bodyStr = response.body.trim();
      if (bodyStr.isEmpty) return {'status': 'ok'};
      try {
        return jsonDecode(bodyStr) as Map<String, dynamic>;
      } catch (_) {
        return {'status': 'ok'};
      }
    } else {
      String detail = 'Error (${response.statusCode})';
      final bodyStr = response.body.trim();
      if (bodyStr.isNotEmpty) {
        try {
          final decoded = jsonDecode(bodyStr);
          if (decoded is Map && decoded.containsKey('detail')) {
            detail = decoded['detail'].toString();
          }
        } catch (_) {}
      }
      throw Exception(detail);
    }
  }

  // Delete dynamic data from School Backend
  static Future<Map<String, dynamic>> deleteSchoolData(
      String apiBaseUrl, String endpoint, String token) async {
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
      'bypass-tunnel-reminder': 'true',
    };

    final response = await _sendRequestWithRedirect(
      apiBaseUrl,
      endpoint,
      (targetUrl) => http.delete(targetUrl, headers: headers).timeout(const Duration(seconds: 5)),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final bodyStr = response.body.trim();
      if (bodyStr.isEmpty) return {'status': 'ok'};
      try {
        return jsonDecode(bodyStr) as Map<String, dynamic>;
      } catch (_) {
        return {'status': 'ok'};
      }
    } else {
      String detail = 'Error (${response.statusCode})';
      final bodyStr = response.body.trim();
      if (bodyStr.isNotEmpty) {
        try {
          final decoded = jsonDecode(bodyStr);
          if (decoded is Map && decoded.containsKey('detail')) {
            detail = decoded['detail'].toString();
          }
        } catch (_) {}
      }
      throw Exception(detail);
    }
  }
}
