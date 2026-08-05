import 'dart:convert';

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
    // Parse modules_enabled / modules
    Map<String, dynamic>? modules;
    final modulesData = json['modules_enabled'] ?? json['modules'];
    if (modulesData != null) {
      if (modulesData is String) {
        try {
          modules = jsonDecode(modulesData) as Map<String, dynamic>;
        } catch (_) {}
      } else if (modulesData is Map) {
        modules = Map<String, dynamic>.from(modulesData as Map);
      }
    }

    return School(
      id: json['id'] as int? ?? 0,
      name: json['name'] as String,
      shortName: json['short_name'] as String?,
      slogan: json['slogan'] as String?,
      domain: json['domain'] as String,
      logoUrl: json['logo_url'] ?? json['logo'] as String?,
      primaryColor: json['primary_color'] ?? '#003366',
      secondaryColor: json['secondary_color'] ?? '#cc9900',
      apiUrl: json['api_url'] ?? json['server_url'] as String?,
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
