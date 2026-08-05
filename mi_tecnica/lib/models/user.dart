class User {
  final int id;
  final String email;
  final String name;
  final String roleName;
  final String? dni;
  final String? domicilio;
  final String? fechaNacimiento;
  final bool acceptedTerms;

  User({
    required this.id,
    required this.email,
    required this.name,
    required this.roleName,
    this.dni,
    this.domicilio,
    this.fechaNacimiento,
    this.acceptedTerms = false,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as int,
      email: json['email'] as String,
      name: json['name'] as String,
      roleName: json['role_name'] ?? json['role'] ?? 'user',
      dni: json['dni'] as String?,
      domicilio: json['domicilio'] as String?,
      fechaNacimiento: json['fecha_nacimiento'] as String?,
      acceptedTerms: json['accepted_terms'] == true || json['accepted_terms'] == 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'role_name': roleName,
      'dni': dni,
      'domicilio': domicilio,
      'fecha_nacimiento': fechaNacimiento,
      'accepted_terms': acceptedTerms,
    };
  }
}
