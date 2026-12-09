class GroupMember {
  final String id;
  final String name;
  final String username;
  final String email;
  final int avatarColorValue;

  const GroupMember({
    required this.id,
    required this.name,
    this.username = '',
    this.email = '',
    this.avatarColorValue = 0xFF6366F1,
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  GroupMember copyWith({
    String? name,
    String? username,
    String? email,
    int? avatarColorValue,
  }) {
    return GroupMember(
      id: id,
      name: name ?? this.name,
      username: username ?? this.username,
      email: email ?? this.email,
      avatarColorValue: avatarColorValue ?? this.avatarColorValue,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'username': username,
        'email': email,
        'avatarColorValue': avatarColorValue,
      };

  factory GroupMember.fromJson(Map<String, dynamic> json) {
    return GroupMember(
      id: json['id'] as String,
      name: json['name'] as String,
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      avatarColorValue: json['avatarColorValue'] as int? ?? 0xFF6366F1,
    );
  }
}
