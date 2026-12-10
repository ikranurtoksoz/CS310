enum UserRole { user, admin }

/// Mirrors the planned `users/{uid}` document. Missing or wrongly typed fields
/// fall back to safe defaults, and the role defaults to the least privileged.
class UserProfile {
  const UserProfile({
    required this.name,
    required this.email,
    this.role = UserRole.user,
    this.defaultDestination = 'Kadikoy',
    this.notifications = true,
  });

  /// Destinations served by the routes leaving campus.
  static const destinations = ['Kadikoy', 'Kurtkoy', 'Pendik', 'Kartal'];

  final String name;
  final String email;
  final UserRole role;
  final String defaultDestination;
  final bool notifications;

  bool get isAdmin => role == UserRole.admin;

  String get firstName => name.trim().split(' ').first;

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    final name = map['name'];
    final email = map['email'];
    final destination = map['defaultDestination'];
    final notifications = map['notifications'];
    return UserProfile(
      name: name is String && name.trim().isNotEmpty ? name : 'Guest',
      email: email is String ? email : '',
      role: map['role'] == 'admin' ? UserRole.admin : UserRole.user,
      defaultDestination: destinations.contains(destination)
          ? destination as String
          : destinations.first,
      notifications: notifications is bool ? notifications : true,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'email': email,
    'role': role.name,
    'defaultDestination': defaultDestination,
    'notifications': notifications,
  };

  UserProfile copyWith({
    String? name,
    String? email,
    UserRole? role,
    String? defaultDestination,
    bool? notifications,
  }) => UserProfile(
    name: name ?? this.name,
    email: email ?? this.email,
    role: role ?? this.role,
    defaultDestination: defaultDestination ?? this.defaultDestination,
    notifications: notifications ?? this.notifications,
  );
}
