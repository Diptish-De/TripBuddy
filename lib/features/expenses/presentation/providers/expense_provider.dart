import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:uuid/uuid.dart';
import '../../../../core/data/local_store.dart';
import '../../../../core/data/trip_collection_notifier.dart';
import '../../../../core/utils/errors.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../domain/balance_calculator.dart';
import '../../domain/expense_entity.dart';
import '../../domain/money_summary.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

const _uuid = Uuid();

class ExpensesNotifier extends TripCollectionNotifier<ExpenseEntity> {
  ExpensesNotifier(super.ref, super.tripId);

  @override
  List<String> get tripTables => const ['expenses'];

  @override
  List<String> get childTables => const ['expense_splits'];

  @override
  List<ExpenseEntity> get localItems => LocalStore.listFor(LocalStore.expenses, tripId);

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
        isPersonal: map['is_personal'] == true,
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
    bool isPersonal = false,
  }) async {
    if (amount <= 0) throw const AppException('Enter an amount greater than zero.');
    if (splitAmong.isEmpty) throw const AppException('Pick at least one person to split with.');

    final shares = BalanceCalculator.splitEqually(amount, splitAmong.length);
    final roundedAmount = (amount * 100).round() / 100;

    if (isCloud) {
      final Map<String, dynamic> inserted;
      try {
        inserted = await db
            .from('expenses')
            .insert({
              'trip_id': tripId,
              'paid_by': paidBy,
              'title': title,
              'amount': roundedAmount,
              'category': category,
              'split_type': splitType,
              'created_by': currentUserId,
              // Only sent for personal ones, so group expenses work on any database version.
              if (isPersonal) 'is_personal': true,
            })
            .select('id')
            .single();
      } on PostgrestException catch (e) {
        if (isPersonal && (e.code == '42703' || e.code == 'PGRST204')) {
          throw const AppException('Personal expenses are not switched on for this server yet.');
        }
        rethrow;
      }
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
    localItems.add(ExpenseEntity(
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
      isPersonal: isPersonal,
    ));
    emitLocal();
  }

  /// Something you bought just for yourself: tracked privately, never split.
  Future<void> addPersonalExpense({
    required String title,
    required double amount,
    required String category,
  }) {
    final me = currentUserId;
    return addExpense(
      title: title,
      amount: amount,
      category: category,
      paidBy: me,
      splitAmong: [me],
      splitType: 'personal',
      isPersonal: true,
    );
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
    localItems.removeWhere((e) => e.id == expenseId);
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

/// Group total, your share, personal spending and balances for the signed-in user.
final moneySummaryProvider = Provider.autoDispose.family<MoneySummary, String>((ref, tripId) {
  final expenses = ref.watch(expensesProvider(tripId)).valueOrNull ?? const [];
  final names = ref.watch(tripMemberNamesProvider(tripId));
  final me = ref.watch(currentUserIdProvider);
  return MoneySummary.of(expenses, me, names);
});
