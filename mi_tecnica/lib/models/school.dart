import 'dart:convert';
import '../core/api/api_client.dart';

class School {
  final int id;
  final String name;
  final String? shortName;
  final String? slogan;
  final String domain;
  final String? logoUrl;
  final String primaryColor;
  final String secondaryColor;
  final String? apiUrl;
  final Map<String, dynamic>? modulesEnabled;

  School({
    required this.id,
    required this.name,
    this.shortName,
    this.slogan,
    required this.domain,
    this.logoUrl,
    required this.primaryColor,
    required this.secondaryColor,
    this.apiUrl,
    this.modulesEnabled,
  });

  factory School.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? modules;
    final modulesData = json['modules_enabled'] ?? json['modules'];
    if (modulesData != null) {
      if (modulesData is String) {
        try {
          modules = jsonDecode(modulesData) as Map<String, dynamic>;
        } catch (_) {}
      } else if (modulesData is Map) {
        modules = Map<String, dynamic>.from(modulesData);
      }
    }

    return School(
      id: json['id'] is int ? json['id'] as int : (int.tryParse(json['id']?.toString() ?? '1') ?? 1),
      name: (json['name'] ?? json['short_name'] ?? 'Mi Técnica').toString(),
      shortName: json['short_name']?.toString(),
      slogan: json['slogan']?.toString(),
      domain: (json['domain'] ?? 'mitecnica.ar').toString(),
      logoUrl: (json['logo_url'] ?? json['logo'])?.toString(),
      primaryColor: (json['primary_color'] ?? json['primaryColor'] ?? '#DC2626').toString(),
      secondaryColor: (json['secondary_color'] ?? json['secondaryColor'] ?? '#F59E0B').toString(),
      apiUrl: (json['api_url'] ?? json['server_url'] ?? json['apiUrl']) != null
          ? ApiClient.formatUrl((json['api_url'] ?? json['server_url'] ?? json['apiUrl']).toString())
          : null,
      modulesEnabled: modules,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'short_name': shortName,
      'slogan': slogan,
      'domain': domain,
      'logo_url': logoUrl,
      'primary_color': primaryColor,
      'secondary_color': secondaryColor,
      'api_url': apiUrl,
      'modules_enabled': modulesEnabled,
    };
  }
}
