enum FriendRequestStatus {
  pending,
  accepted,
  declined,
}

class FriendRequest {
  final String id;
  final String fromName;
  final String fromUsername;
  final String fromEmail;
  final String toUsername;
  final FriendRequestStatus status;
  final DateTime createdAt;

  const FriendRequest({
    required this.id,
    required this.fromName,
    required this.fromUsername,
    this.fromEmail = '',
    required this.toUsername,
    this.status = FriendRequestStatus.pending,
    required this.createdAt,
  });

  FriendRequest copyWith({FriendRequestStatus? status}) {
    return FriendRequest(
      id: id,
      fromName: fromName,
      fromUsername: fromUsername,
      fromEmail: fromEmail,
      toUsername: toUsername,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fromName': fromName,
        'fromUsername': fromUsername,
        'fromEmail': fromEmail,
        'toUsername': toUsername,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
      };

  factory FriendRequest.fromJson(Map<String, dynamic> json) {
    return FriendRequest(
      id: json['id'] as String,
      fromName: json['fromName'] as String? ??
          json['from_name'] as String? ??
          'Friend',
      fromUsername: json['fromUsername'] as String? ??
          json['from_username'] as String? ??
          '',
      fromEmail: json['fromEmail'] as String? ??
          json['from_email'] as String? ??
          '',
      toUsername: json['toUsername'] as String? ??
          json['to_username'] as String? ??
          '',
      status: FriendRequestStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => FriendRequestStatus.pending,
      ),
      createdAt: DateTime.tryParse(
            json['createdAt'] as String? ??
                json['created_at'] as String? ??
                '',
          ) ??
          DateTime.now(),
    );
  }
}
