class ExpenseEntity {
  final String id;
  final String tripId;
  final String paidBy;
  final String paidByName;
  final String title;
  final double amount;
  final String currency;
  final String category; // 'food' | 'transport' | 'stay' | 'activity' | 'shopping' | 'other' | 'settlement'
  final String splitType; // 'equal' | 'settlement'
  final List<ExpenseSplitEntity> splits;
  final DateTime createdAt;

  /// Who logged it (may differ from [paidBy]). Null for older rows.
  final String? createdBy;

  /// Personal spending: only visible to the person who paid, never split.
  final bool isPersonal;

  const ExpenseEntity({
    required this.id,
    required this.tripId,
    required this.paidBy,
    required this.paidByName,
    required this.title,
    required this.amount,
    this.currency = 'INR',
    required this.category,
    this.splitType = 'equal',
    this.splits = const [],
    required this.createdAt,
    this.createdBy,
    this.isPersonal = false,
  });

  bool get isSettlement => category == 'settlement' || splitType == 'settlement';

  /// A shared expense that is split between friends (not personal, not a payback).
  bool get isGroupSpend => !isPersonal && !isSettlement;

  /// How many people share this expense.
  int get splitCount => splits.where((s) => s.amount > 0).length;

  /// How much of this expense is [userId]'s share.
  double shareOf(String userId) {
    var total = 0.0;
    for (final s in splits) {
      if (s.userId == userId) total += s.amount;
    }
    return total;
  }

  /// Positive: [userId] is owed this much from this expense. Negative: they owe.
  double netFor(String userId) => (paidBy == userId ? amount : 0) - shareOf(userId);
}

class ExpenseSplitEntity {
  final String id;
  final String expenseId;
  final String userId;
  final String userName;
  final double amount;

  const ExpenseSplitEntity({
    required this.id,
    required this.expenseId,
    required this.userId,
    required this.userName,
    required this.amount,
  });
}

class BalanceEntry {
  final String fromUserId;
  final String fromUserName;
  final String toUserId;
  final String toUserName;
  final double amount;

  const BalanceEntry({
    required this.fromUserId,
    required this.fromUserName,
    required this.toUserId,
    required this.toUserName,
    required this.amount,
  });
}
