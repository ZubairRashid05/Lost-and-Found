// Class that stores the profile information used in the app
class UserProfile {
  // String variable for the user's Id
  final String id;
  // String variable for the username
  final String username;
  // String variable for the user's email
  final String email;
  // Boolean variable for whether the user is suspended
  final bool isSuspended;

  // UserProfile constructor
  const UserProfile({
    required this.id,
    required this.username,
    required this.email,
    this.isSuspended = false,
  });

  // Function to read a user profile from a Supabase row
  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      id: map['id'] as String,
      username: map['username'] as String? ?? 'Unknown user',
      email: map['email'] as String? ?? '',
      isSuspended: map['is_suspended'] as bool? ?? false,
    );
  }

  // Function to make a copy with a different suspension status
  UserProfile copyWith({bool? isSuspended}) {
    return UserProfile(
      id: id,
      username: username,
      email: email,
      isSuspended: isSuspended ?? this.isSuspended,
    );
  }
}
