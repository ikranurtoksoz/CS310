class AppUser {
  final String uid;
  final String name;
  final String email;
  final String role;
  final String defaultDestination;
  final bool notifications;

  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    this.role = 'user',
    this.defaultDestination = 'Kadıköy',
    this.notifications = true,
  });

  bool get isAdmin => role == 'admin';

  factory AppUser.fromMap(String uid, Map<String, dynamic> map) {
    return AppUser(
      uid: uid,
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      role: map['role'] as String? ?? 'user',
      defaultDestination: map['defaultDestination'] as String? ?? 'Kadıköy',
      notifications: map['notifications'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'role': role,
      'defaultDestination': defaultDestination,
      'notifications': notifications,
    };
  }
}
