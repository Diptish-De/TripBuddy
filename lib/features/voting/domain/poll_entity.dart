class PollEntity {
  final String id;
  final String tripId;
  final String question;
  final bool isActive;
  final bool allowMultiple;
  final String createdBy;
  final String createdByName;
  final DateTime createdAt;
  final DateTime? endsAt;
  final List<PollOptionEntity> options;

  const PollEntity({
    required this.id,
    required this.tripId,
    required this.question,
    this.isActive = true,
    this.allowMultiple = false,
    required this.createdBy,
    required this.createdByName,
    required this.createdAt,
    this.endsAt,
    this.options = const [],
  });

  int get totalVotes => options.fold(0, (sum, o) => sum + o.votes.length);

  /// Number of distinct people who voted (differs from totalVotes for multi-choice).
  int get voterCount => {for (final o in options) ...o.votes.map((v) => v.userId)}.length;

  bool hasVoted(String userId) => options.any((o) => o.hasVoted(userId));

  PollEntity copyWith({
    bool? isActive,
    List<PollOptionEntity>? options,
  }) {
    return PollEntity(
      id: id,
      tripId: tripId,
      question: question,
      isActive: isActive ?? this.isActive,
      allowMultiple: allowMultiple,
      createdBy: createdBy,
      createdByName: createdByName,
      createdAt: createdAt,
      endsAt: endsAt,
      options: options ?? this.options,
    );
  }
}

class PollOptionEntity {
  final String id;
  final String pollId;
  final String optionText;
  final int sortOrder;
  final List<PollVoteEntity> votes;

  const PollOptionEntity({
    required this.id,
    required this.pollId,
    required this.optionText,
    required this.sortOrder,
    this.votes = const [],
  });

  bool hasVoted(String userId) => votes.any((v) => v.userId == userId);

  double votePercentage(int totalVotes) {
    if (totalVotes == 0) return 0;
    return votes.length / totalVotes;
  }

  PollOptionEntity copyWith({
    String? optionText,
    int? sortOrder,
    List<PollVoteEntity>? votes,
  }) {
    return PollOptionEntity(
      id: id,
      pollId: pollId,
      optionText: optionText ?? this.optionText,
      sortOrder: sortOrder ?? this.sortOrder,
      votes: votes ?? this.votes,
    );
  }
}

class PollVoteEntity {
  final String id;
  final String optionId;
  final String userId;
  final String userName;

  const PollVoteEntity({
    required this.id,
    required this.optionId,
    required this.userId,
    required this.userName,
  });
}
