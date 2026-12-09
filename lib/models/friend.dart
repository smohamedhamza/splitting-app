class Friend {
  final String id;
  final String name;
  final String username;
  final String email;
  final int avatarColorValue;
  final bool isLinked;
  final DateTime addedAt;

  const Friend({
    required this.id,
    required this.name,
    this.username = '',
    this.email = '',
    this.avatarColorValue = 0xFF06B6D4,
    this.isLinked = false,
    required this.addedAt,
  });

  String get handle => username.isNotEmpty
      ? (username.startsWith('@') ? username : '@$username')
      : (email.isNotEmpty ? email : name);

  Friend copyWith({
    String? name,
    String? username,
    String? email,
    int? avatarColorValue,
    bool? isLinked,
  }) {
    return Friend(
      id: id,
      name: name ?? this.name,
      username: username ?? this.username,
      email: email ?? this.email,
      avatarColorValue: avatarColorValue ?? this.avatarColorValue,
      isLinked: isLinked ?? this.isLinked,
      addedAt: addedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'username': username,
        'email': email,
        'avatarColorValue': avatarColorValue,
        'isLinked': isLinked,
        'addedAt': addedAt.toIso8601String(),
      };

  factory Friend.fromJson(Map<String, dynamic> json) {
    return Friend(
      id: json['id'] as String,
      name: json['name'] as String,
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      avatarColorValue: json['avatarColorValue'] as int? ?? 0xFF06B6D4,
      isLinked: json['isLinked'] as bool? ?? false,
      addedAt: DateTime.tryParse(json['addedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
