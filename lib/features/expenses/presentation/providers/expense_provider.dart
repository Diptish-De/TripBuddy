import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/data/demo_store.dart';
import '../../../../core/data/trip_collection_notifier.dart';
import '../../../../core/utils/errors.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../domain/balance_calculator.dart';
import '../../domain/expense_entity.dart';

const _uuid = Uuid();

class ExpensesNotifier extends TripCollectionNotifier<ExpenseEntity> {
  ExpensesNotifier(super.ref, super.tripId);

  @override
  List<String> get tripTables => const ['expenses'];

  @override
  List<String> get childTables => const ['expense_splits'];

  @override
  List<ExpenseEntity> get demoItems => DemoStore.listFor(DemoStore.expenses, tripId);

  @override
  String idOf(ExpenseEntity item) => item.id;

  @override
  List<ExpenseEntity> sortItems(List<ExpenseEntity> items) =>
      [...items]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Map<String, String> get _names => ref.read(tripMemberNamesProvider(tripId));

  @override
  Future<List<ExpenseEntity>> fetchCloud() async {
    final rows = await db
        .from('expenses')
        .select('*, splits:expense_splits(*)')
        .eq('trip_id', tripId)
        .order('created_at', ascending: false);
    final names = _names;

    return rows.map((map) {
      final expId = map['id'] as String;
      final paidBy = map['paid_by'] as String;
      return ExpenseEntity(
        id: expId,
        tripId: tripId,
        paidBy: paidBy,
        paidByName: names[paidBy] ?? 'Former member',
        title: map['title'] as String? ?? '',
        amount: (map['amount'] as num).toDouble(),
        category: map['category'] as String? ?? 'other',
        splitType: map['split_type'] as String? ?? 'equal',
        splits: (map['splits'] as List? ?? const []).map((s) {
          final uid = s['user_id'] as String;
          return ExpenseSplitEntity(
            id: s['id'] as String,
            expenseId: expId,
            userId: uid,
            userName: names[uid] ?? 'Former member',
            amount: (s['amount'] as num).toDouble(),
          );
        }).toList(),
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        createdBy: map['created_by'] as String?,
      );
    }).toList();
  }

  Future<void> addExpense({
    required String title,
    required double amount,
    required String category,
    required String paidBy,
    required List<String> splitAmong,
    String splitType = 'equal',
  }) async {
    if (amount <= 0) throw const AppException('Enter an amount greater than zero.');
    if (splitAmong.isEmpty) throw const AppException('Pick at least one person to split with.');

    final shares = BalanceCalculator.splitEqually(amount, splitAmong.length);
    final roundedAmount = (amount * 100).round() / 100;

    if (isCloud) {
      final inserted = await db
          .from('expenses')
          .insert({
            'trip_id': tripId,
            'paid_by': paidBy,
            'title': title,
            'amount': roundedAmount,
            'category': category,
            'split_type': splitType,
            'created_by': currentUserId,
          })
          .select('id')
          .single();
      final expId = inserted['id'] as String;
      try {
        await db.from('expense_splits').insert([
          for (var i = 0; i < splitAmong.length; i++)
            {'expense_id': expId, 'user_id': splitAmong[i], 'amount': shares[i]},
        ]);
      } catch (_) {
        // Don't leave an expense with no splits behind.
        await db.from('expenses').delete().eq('id', expId);
        rethrow;
      }
      await refresh();
      return;
    }

    final names = _names;
    final expId = _uuid.v4();
    demoItems.add(ExpenseEntity(
      id: expId,
      tripId: tripId,
      paidBy: paidBy,
      paidByName: names[paidBy] ?? 'Member',
      title: title,
      amount: roundedAmount,
      category: category,
      splitType: splitType,
      splits: [
        for (var i = 0; i < splitAmong.length; i++)
          ExpenseSplitEntity(
            id: _uuid.v4(),
            expenseId: expId,
            userId: splitAmong[i],
            userName: names[splitAmong[i]] ?? 'Member',
            amount: shares[i],
          ),
      ],
      createdAt: DateTime.now(),
      createdBy: currentUserId,
    ));
    emitDemo();
  }

  /// Records that [fromUserId] paid [toUserId] back.
  Future<void> settleDebt({
    required String fromUserId,
    required String fromUserName,
    required String toUserId,
    required String toUserName,
    required double amount,
  }) {
    return addExpense(
      title: '$fromUserName paid $toUserName',
      amount: amount,
      category: 'settlement',
      paidBy: fromUserId,
      splitAmong: [toUserId],
      splitType: 'settlement',
    );
  }

  Future<void> removeExpense(String expenseId) async {
    final previous = items;
    setItems(previous.where((e) => e.id != expenseId).toList());
    if (isCloud) {
      try {
        // Splits are removed by ON DELETE CASCADE.
        final deleted = await db.from('expenses').delete().eq('id', expenseId).select('id');
        if (deleted.isEmpty) throw const AppException("Couldn't delete this expense.");
      } catch (_) {
        setItems(previous);
        rethrow;
      }
      return;
    }
    demoItems.removeWhere((e) => e.id == expenseId);
  }
}

final expensesProvider = StateNotifierProvider.autoDispose
    .family<ExpensesNotifier, AsyncValue<List<ExpenseEntity>>, String>(
  (ref, tripId) => ExpensesNotifier(ref, tripId),
);

final balancesProvider = Provider.autoDispose.family<List<BalanceEntry>, String>((ref, tripId) {
  final expenses = ref.watch(expensesProvider(tripId)).valueOrNull ?? const [];
  final names = ref.watch(tripMemberNamesProvider(tripId));
  return BalanceCalculator.simplifyDebts(expenses, names);
});
