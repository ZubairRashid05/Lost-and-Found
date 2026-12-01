class UserProfile {
  final String id;
  final String username;
  final String email;
  final bool isSuspended;

  const UserProfile({
    required this.id,
    required this.username,
    required this.email,
    this.isSuspended = false,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      id: map['id'] as String,
      username: map['username'] as String? ?? 'Unknown user',
      email: map['email'] as String? ?? '',
      isSuspended: map['is_suspended'] as bool? ?? false,
    );
  }

  UserProfile copyWith({bool? isSuspended}) {
    return UserProfile(
      id: id,
      username: username,
      email: email,
      isSuspended: isSuspended ?? this.isSuspended,
    );
  }
}
