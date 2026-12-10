import 'package:flutter_test/flutter_test.dart';
import 'package:trip_buddy/core/utils/formatters.dart';
import 'package:trip_buddy/core/utils/validators.dart';
import 'package:trip_buddy/features/expenses/domain/balance_calculator.dart';
import 'package:trip_buddy/features/expenses/domain/expense_entity.dart';
import 'package:trip_buddy/features/trips/domain/trip_entity.dart';

TripEntity tripFrom(DateTime start, DateTime end) => TripEntity(
      id: 't',
      name: 'Test',
      destination: 'Somewhere',
      startDate: start,
      endDate: end,
      inviteCode: 'ABC123',
      createdBy: 'u1',
      createdAt: DateTime(2026),
    );

ExpenseEntity expense(String paidBy, double amount, Map<String, double> splits, {String category = 'food'}) =>
    ExpenseEntity(
      id: '$paidBy-$amount',
      tripId: 't',
      paidBy: paidBy,
      paidByName: paidBy,
      title: 'x',
      amount: amount,
      category: category,
      createdAt: DateTime(2026),
      splits: [
        for (final e in splits.entries)
          ExpenseSplitEntity(id: e.key, expenseId: 'x', userId: e.key, userName: e.key, amount: e.value),
      ],
    );

void main() {
  group('BalanceCalculator.splitEqually', () {
    test('shares always add up to the total, to the paisa', () {
      for (final amount in [100.0, 1000.0, 999.99, 0.01, 1234.56, 10.0, 7.0]) {
        for (var n = 1; n <= 9; n++) {
          final shares = BalanceCalculator.splitEqually(amount, n);
          expect(shares.length, n);
          final totalPaise = shares.fold<int>(0, (s, x) => s + (x * 100).round());
          expect(totalPaise, (amount * 100).round(), reason: '$amount / $n');
          // No share differs from another by more than one paisa.
          final paise = shares.map((x) => (x * 100).round()).toList();
          expect(paise.reduce((a, b) => a > b ? a : b) - paise.reduce((a, b) => a < b ? a : b), lessThanOrEqualTo(1));
        }
      }
    });

    test('100 split 3 ways', () {
      expect(BalanceCalculator.splitEqually(100, 3), [33.34, 33.33, 33.33]);
    });

    test('zero people gives no shares', () {
      expect(BalanceCalculator.splitEqually(100, 0), isEmpty);
    });
  });

  group('Expense helpers', () {
    test('netFor and shareOf', () {
      final e = expense('a', 300, {'a': 100, 'b': 100, 'c': 100});
      expect(e.shareOf('a'), 100);
      expect(e.netFor('a'), 200);
      expect(e.netFor('b'), -100);
      expect(e.netFor('z'), 0);
    });

    test('a settlement zeroes out the debt it pays', () {
      final dinner = expense('a', 200, {'a': 100, 'b': 100});
      final payback = expense('b', 100, {'a': 100}, category: 'settlement');
      expect(payback.isSettlement, isTrue);
      expect(BalanceCalculator.simplifyDebts([dinner], {'a': 'A', 'b': 'B'}).single.amount, 100);
      expect(BalanceCalculator.simplifyDebts([dinner, payback], {'a': 'A', 'b': 'B'}), isEmpty);
    });

    test('debts are simplified to at most n-1 payments', () {
      final expenses = [
        expense('a', 300, {'a': 100, 'b': 100, 'c': 100}),
        expense('b', 600, {'a': 200, 'b': 200, 'c': 200}),
        expense('c', 90, {'a': 30, 'b': 30, 'c': 30}),
      ];
      final result = BalanceCalculator.simplifyDebts(expenses, {'a': 'A', 'b': 'B', 'c': 'C'});
      expect(result.length, lessThanOrEqualTo(2));
      // Applying the payments leaves everyone at zero.
      final net = BalanceCalculator.netBalances(expenses);
      for (final r in result) {
        net[r.fromUserId] = net[r.fromUserId]! + r.amount;
        net[r.toUserId] = net[r.toUserId]! - r.amount;
      }
      for (final v in net.values) {
        expect(v.abs(), lessThan(0.01));
      }
    });
  });

  group('TripEntity dates', () {
    final today = DateTime.now();
    final d = DateTime(today.year, today.month, today.day);

    test('a trip that starts today is ongoing, not upcoming', () {
      // Start time later today should not matter.
      final trip = tripFrom(d.add(const Duration(hours: 20)), d.add(const Duration(days: 3)));
      expect(trip.isOngoing, isTrue);
      expect(trip.isUpcoming, isFalse);
      expect(trip.currentDayNumber, 1);
    });

    test('a trip that ends today is still ongoing', () {
      final trip = tripFrom(d.subtract(const Duration(days: 4)), d);
      expect(trip.isOngoing, isTrue);
      expect(trip.isPast, isFalse);
      expect(trip.currentDayNumber, 5);
    });

    test('upcoming and past', () {
      final upcoming = tripFrom(d.add(const Duration(days: 12)), d.add(const Duration(days: 16)));
      expect(upcoming.isUpcoming, isTrue);
      expect(upcoming.daysUntilStart, 12);
      expect(upcoming.durationDays, 5);
      expect(upcoming.days.length, 5);

      final past = tripFrom(d.subtract(const Duration(days: 10)), d.subtract(const Duration(days: 1)));
      expect(past.isPast, isTrue);
    });
  });

  group('Formatters', () {
    test('currency uses Indian grouping and drops .00', () {
      expect(AppFormatters.currency(1500), '₹1,500');
      expect(AppFormatters.currency(150000), '₹1,50,000');
      expect(AppFormatters.currency(99.5), '₹99.50');
    });

    test('trip duration', () {
      expect(AppFormatters.tripDuration(DateTime(2026, 1, 1), DateTime(2026, 1, 5)), '5 days · 4 nights');
      expect(AppFormatters.tripDuration(DateTime(2026, 1, 1), DateTime(2026, 1, 1)), '1 day');
    });

    test('initials and first name', () {
      expect(AppFormatters.initials('Priya Sharma'), 'PS');
      expect(AppFormatters.initials('alex'), 'A');
      expect(AppFormatters.firstName('  Rahul  Verma '), 'Rahul');
    });
  });

  group('Validators', () {
    test('email', () {
      expect(Validators.email('friend+trip@gmail.com'), isNull);
      expect(Validators.email('a@b.co'), isNull);
      expect(Validators.email('not-an-email'), isNotNull);
      expect(Validators.email(''), isNotNull);
    });
  });
}
