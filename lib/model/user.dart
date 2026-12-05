class UserProfile {
  final String id;
  final String username;
  final String email;
  final String phone;
  String get contact => phone.isNotEmpty ? phone : email;
  final bool isSuspended;

  const UserProfile({
    required this.id,
    required this.username,
    required this.email,
    this.phone = '',
    this.isSuspended = false,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      id: map['id'] as String,
      username: map['username'] as String? ?? 'Unknown user',
      email: map['email'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      isSuspended: map['is_suspended'] as bool? ?? false,
    );
  }

  UserProfile copyWith({bool? isSuspended}) {
    return UserProfile(
      id: id,
      username: username,
      email: email,
      phone: phone,
      isSuspended: isSuspended ?? this.isSuspended,
    );
  }
}
