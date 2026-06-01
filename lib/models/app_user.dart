// lib/models/app_user.dart
// Modelo simplificado — solo existe el rol de alumno.

class AppUser {
  final String uid;
  final String name;
  final String email; // interno: nombre@autech.app
  final DateTime createdAt;

  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.createdAt,
  });

  factory AppUser.fromMap(String uid, Map<String, dynamic> map) => AppUser(
        uid:       uid,
        name:      map['name']       as String? ?? '',
        email:     map['email']      as String? ?? '',
        createdAt: map['created_at'] != null
            ? DateTime.parse(map['created_at'] as String)
            : DateTime.now(),
      );

  Map<String, dynamic> toMap() => {
        'name':       name,
        'email':      email,
        'created_at': createdAt.toIso8601String(),
      };
}
