import 'balance_calculator.dart';
import 'expense_entity.dart';

/// Everything the money screens show for one person in one trip, worked out
/// in one place so every number on screen agrees.
class MoneySummary {
  /// Shared spending of the whole group (no paybacks, no personal items).
  final double groupTotal;

  /// Your part of the shared spending.
  final double myGroupShare;

  /// How much you paid for shared bills (for everyone).
  final double iPaidForGroup;

  /// Your personal spending (only you see it).
  final double personalTotal;

  /// Positive: friends owe you overall. Negative: you owe.
  final double balance;

  /// Simplified "who pays whom" for the whole trip.
  final List<BalanceEntry> debts;

  final int groupCount;
  final int personalCount;

  const MoneySummary({
    required this.groupTotal,
    required this.myGroupShare,
    required this.iPaidForGroup,
    required this.personalTotal,
    required this.balance,
    required this.debts,
    required this.groupCount,
    required this.personalCount,
  });

  /// Personal + your share of group spending.
  double get myTotal => personalTotal + myGroupShare;

  /// Payments you still need to make.
  List<BalanceEntry> debtsFrom(String userId) => debts.where((d) => d.fromUserId == userId).toList();

  /// Payments friends still owe you.
  List<BalanceEntry> debtsTo(String userId) => debts.where((d) => d.toUserId == userId).toList();

  static MoneySummary of(List<ExpenseEntity> expenses, String me, Map<String, String> names) {
    var groupTotal = 0.0, myShare = 0.0, iPaid = 0.0, personal = 0.0, balance = 0.0;
    var groupCount = 0, personalCount = 0;
    final shared = <ExpenseEntity>[];
    for (final e in expenses) {
      if (e.isPersonal) {
        if (e.paidBy == me) {
          personal += e.amount;
          personalCount++;
        }
        continue;
      }
      shared.add(e);
      balance += e.netFor(me);
      if (e.isSettlement) continue;
      groupTotal += e.amount;
      groupCount++;
      myShare += e.shareOf(me);
      if (e.paidBy == me) iPaid += e.amount;
    }
    return MoneySummary(
      groupTotal: groupTotal,
      myGroupShare: myShare,
      iPaidForGroup: iPaid,
      personalTotal: personal,
      balance: balance,
      debts: BalanceCalculator.simplifyDebts(shared, names),
      groupCount: groupCount,
      personalCount: personalCount,
    );
  }
}
