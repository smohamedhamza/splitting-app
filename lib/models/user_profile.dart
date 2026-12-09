class UserProfile {
  final String id;
  final String name;
  final String username;
  final String email;
  final int avatarColorValue;
  final DateTime createdAt;

  const UserProfile({
    required this.id,
    required this.name,
    required this.username,
    this.email = '',
    this.avatarColorValue = 0xFF6366F1,
    required this.createdAt,
  });

  UserProfile copyWith({
    String? name,
    String? username,
    String? email,
    int? avatarColorValue,
  }) {
    return UserProfile(
      id: id,
      name: name ?? this.name,
      username: username ?? this.username,
      email: email ?? this.email,
      avatarColorValue: avatarColorValue ?? this.avatarColorValue,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'username': username,
        'email': email,
        'avatarColorValue': avatarColorValue,
        'createdAt': createdAt.toIso8601String(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      name: json['name'] as String,
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      avatarColorValue: json['avatarColorValue'] as int? ?? 0xFF6366F1,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
