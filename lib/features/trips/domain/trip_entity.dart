import '../../auth/domain/user_entity.dart';

class TripEntity {
  final String id;
  final String name;
  final String? description;
  final String destination;
  final String? coverImageUrl;
  final DateTime startDate;
  final DateTime endDate;
  final String inviteCode;
  final String createdBy;
  final DateTime createdAt;
  final List<TripMemberEntity> members;

  /// Optional spending budget for the whole group (INR).
  final double? budget;

  const TripEntity({
    required this.id,
    required this.name,
    this.description,
    required this.destination,
    this.coverImageUrl,
    required this.startDate,
    required this.endDate,
    required this.inviteCode,
    required this.createdBy,
    required this.createdAt,
    this.members = const [],
    this.budget,
  });

  bool get hasBudget => budget != null && budget! > 0;

  TripMemberEntity? member(String userId) => members.where((m) => m.userId == userId).firstOrNull;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime get _start => _day(startDate);
  DateTime get _end => _day(endDate);
  DateTime get _today => _day(DateTime.now());

  int get durationDays => _end.difference(_start).inDays + 1;
  int get durationNights => _end.difference(_start).inDays;

  /// Compared by calendar day, so the whole last day still counts as ongoing.
  bool get isUpcoming => _start.isAfter(_today);
  bool get isOngoing => !_today.isBefore(_start) && !_today.isAfter(_end);
  bool get isPast => _end.isBefore(_today);

  int get daysUntilStart => _start.difference(_today).inDays;

  /// 1-based day number of [date] within the trip (may be <1 or >duration).
  int dayNumberOf(DateTime date) => _day(date).difference(_start).inDays + 1;

  int get currentDayNumber => dayNumberOf(DateTime.now());

  List<DateTime> get days {
    final count = durationDays.clamp(1, 366);
    return List.generate(count, (i) => DateTime(_start.year, _start.month, _start.day + i));
  }

  bool isAdmin(String userId) =>
      createdBy == userId || members.any((m) => m.userId == userId && m.isAdmin);

  String memberName(String userId) {
    for (final m in members) {
      if (m.userId == userId) return m.user?.displayName ?? 'Member';
    }
    return 'Former member';
  }

  Map<String, String> get memberNames => {
        for (final m in members) m.userId: m.user?.displayName ?? 'Member',
      };

  TripEntity copyWith({
    String? name,
    String? description,
    String? destination,
    String? coverImageUrl,
    DateTime? startDate,
    DateTime? endDate,
    List<TripMemberEntity>? members,
    double? budget,
  }) {
    return TripEntity(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      destination: destination ?? this.destination,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      inviteCode: inviteCode,
      createdBy: createdBy,
      createdAt: createdAt,
      members: members ?? this.members,
      budget: budget ?? this.budget,
    );
  }
}

class TripMemberEntity {
  final String id;
  final String tripId;
  final String userId;
  final String role; // 'admin' | 'member'
  final DateTime joinedAt;
  final UserEntity? user;

  const TripMemberEntity({
    required this.id,
    required this.tripId,
    required this.userId,
    required this.role,
    required this.joinedAt,
    this.user,
  });

  bool get isAdmin => role == 'admin';
  String get displayName => user?.displayName ?? 'Member';
}
