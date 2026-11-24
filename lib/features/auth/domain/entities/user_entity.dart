enum UserRole {
  admin,
  driver,
}

class UserEntity {
  final String id;
  final String name;
  final String email;
  final String phone;
  final UserRole role;
  final String? driverId;
  final String? avatarUrl;

  const UserEntity({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    this.driverId,
    this.avatarUrl,
  });

  bool get isAdmin => role == UserRole.admin;
  bool get isDriver => role == UserRole.driver;
}
