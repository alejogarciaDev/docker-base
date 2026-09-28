class User {
  final int id;
  final String email;
  final String name;
  final String roleName;
  final String? dni;
  final String? domicilio;
  final String? fechaNacimiento;
  final bool acceptedTerms;
  final bool mustChangePassword;
  final String accountStatus;
  final String identityStatus;

  User({
    required this.id,
    required this.email,
    required this.name,
    required this.roleName,
    this.dni,
    this.domicilio,
    this.fechaNacimiento,
    this.acceptedTerms = false,
    this.mustChangePassword = false,
    this.accountStatus = 'ACTIVA',
    this.identityStatus = 'NO_VERIFICADA',
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] is int ? json['id'] as int : (int.tryParse(json['id']?.toString() ?? '1') ?? 1),
      email: (json['email'] ?? '').toString(),
      name: (json['name'] ?? json['email'] ?? 'Usuario').toString(),
      roleName: (json['role_name'] ?? json['role'] ?? 'user').toString(),
      dni: json['dni']?.toString(),
      domicilio: json['domicilio']?.toString(),
      fechaNacimiento: json['fecha_nacimiento']?.toString(),
      acceptedTerms: json['accepted_terms'] == true || json['accepted_terms'] == 1 || json['accepted_terms'] == 'true',
      mustChangePassword: json['must_change_password'] == true || json['must_change_password'] == 1 || json['must_change_password'] == 'true',
      accountStatus: (json['account_status'] ?? 'ACTIVA').toString(),
      identityStatus: (json['identity_status'] ?? 'NO_VERIFICADA').toString(),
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
      'must_change_password': mustChangePassword,
      'account_status': accountStatus,
      'identity_status': identityStatus,
    };
  }
}
