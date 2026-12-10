class UserEntity {
  final String id;
  final String displayName;
  final String email;
  final String? avatarUrl;
  final DateTime createdAt;

  /// UPI ID (VPA) friends use to pay this person back, e.g. `name@okaxis`.
  /// Null or empty when they haven't added one.
  final String? upiId;

  const UserEntity({
    required this.id,
    required this.displayName,
    required this.email,
    this.avatarUrl,
    required this.createdAt,
    this.upiId,
  });

  bool get hasUpi => upiId != null && upiId!.trim().isNotEmpty;

  String get firstName {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return 'Traveler';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  UserEntity copyWith({
    String? displayName,
    String? email,
    String? avatarUrl,
    String? upiId,
  }) {
    return UserEntity(
      id: id,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      createdAt: createdAt,
      upiId: upiId ?? this.upiId,
    );
  }
}
