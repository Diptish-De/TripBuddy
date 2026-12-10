import 'expense_entity.dart';

class BalanceCalculator {
  /// Splits [amount] equally between [count] people in whole paise, so the
  /// shares always add up exactly to the total (the first few people absorb
  /// the leftover paise).
  static List<double> splitEqually(double amount, int count) {
    if (count <= 0) return const [];
    final totalPaise = (amount * 100).round();
    final base = totalPaise ~/ count;
    final remainder = totalPaise - base * count;
    return List.generate(count, (i) => (base + (i < remainder ? 1 : 0)) / 100);
  }

  /// Net balance per user: positive = is owed money, negative = owes money.
  static Map<String, double> netBalances(List<ExpenseEntity> expenses) {
    final Map<String, double> net = {};
    for (final expense in expenses) {
      // Personal spending never involves anyone else.
      if (expense.isPersonal) continue;
      net[expense.paidBy] = (net[expense.paidBy] ?? 0) + expense.amount;
      for (final split in expense.splits) {
        net[split.userId] = (net[split.userId] ?? 0) - split.amount;
      }
    }
    return net;
  }

  /// Computes the minimum set of payments that settles everyone up.
  static List<BalanceEntry> simplifyDebts(
    List<ExpenseEntity> expenses,
    Map<String, String> userNames,
  ) {
    final netBalances = BalanceCalculator.netBalances(expenses);

    final debtors = <MapEntry<String, double>>[];
    final creditors = <MapEntry<String, double>>[];

    netBalances.forEach((userId, balance) {
      if (balance < -0.01) {
        debtors.add(MapEntry(userId, -balance));
      } else if (balance > 0.01) {
        creditors.add(MapEntry(userId, balance));
      }
    });

    debtors.sort((a, b) => b.value.compareTo(a.value));
    creditors.sort((a, b) => b.value.compareTo(a.value));

    final results = <BalanceEntry>[];
    var di = 0, ci = 0;
    final debtAmounts = debtors.map((e) => e.value).toList();
    final creditAmounts = creditors.map((e) => e.value).toList();

    while (di < debtors.length && ci < creditors.length) {
      final amount = debtAmounts[di] < creditAmounts[ci] ? debtAmounts[di] : creditAmounts[ci];

      if (amount >= 0.01) {
        results.add(BalanceEntry(
          fromUserId: debtors[di].key,
          fromUserName: userNames[debtors[di].key] ?? 'Unknown',
          toUserId: creditors[ci].key,
          toUserName: userNames[creditors[ci].key] ?? 'Unknown',
          amount: double.parse(amount.toStringAsFixed(2)),
        ));
      }

      debtAmounts[di] -= amount;
      creditAmounts[ci] -= amount;

      if (debtAmounts[di] < 0.01) di++;
      if (creditAmounts[ci] < 0.01) ci++;
    }

    return results;
  }

  static Map<String, double> totalSpentPerUser(List<ExpenseEntity> expenses) {
    final Map<String, double> totals = {};
    for (final expense in expenses) {
      totals[expense.paidBy] = (totals[expense.paidBy] ?? 0) + expense.amount;
    }
    return totals;
  }

  static double totalTripExpense(List<ExpenseEntity> expenses) {
    return expenses.fold(0.0, (sum, e) => sum + e.amount);
  }

  static Map<String, double> expensesByCategory(List<ExpenseEntity> expenses) {
    final Map<String, double> categories = {};
    for (final expense in expenses) {
      categories[expense.category] = (categories[expense.category] ?? 0) + expense.amount;
    }
    return categories;
  }
}
