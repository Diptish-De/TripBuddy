import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/design/tb.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../payments/upi.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../domain/balance_calculator.dart';
import '../../domain/expense_entity.dart';
import '../../domain/money_summary.dart';
import '../providers/expense_provider.dart';

const expenseCategories = ['food', 'transport', 'stay', 'activity', 'shopping', 'other'];

String expenseCategoryLabel(String category) => switch (category) {
      'food' => 'Food & drinks',
      'transport' => 'Travel',
      'stay' => 'Stay',
      'activity' => 'Fun & activities',
      'shopping' => 'Shopping',
      'settlement' => 'Payback',
      _ => 'Other',
    };

String expenseEmoji(String category) => switch (category) {
      'food' => '🍝',
      'transport' => '🚆',
      'stay' => '🏠',
      'activity' => '🎟️',
      'shopping' => '🛍️',
      'settlement' => '🤝',
      _ => '🧾',
    };

/// Digits with up to two decimals.
class _AmountFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    return RegExp(r'^\d{0,8}(\.\d{0,2})?$').hasMatch(text) ? newValue : oldValue;
  }
}

double _parseAmount(String text) => double.tryParse(text.trim()) ?? 0;

Widget _amountField(TextEditingController controller, {bool autofocus = false, ValueChanged<String>? onChanged}) {
  return TextField(
    controller: controller,
    autofocus: autofocus,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [_AmountFormatter()],
    onChanged: onChanged,
    style: TB.h(22),
    decoration: InputDecoration(
      hintText: '0',
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 14, right: 6),
        child: Text('₹', style: TB.h(20)),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    ),
  );
}

Widget _categoryDropdown(String value, ValueChanged<String> onChanged) {
  return DropdownButtonFormField<String>(
    value: value,
    isExpanded: true,
    icon: const Icon(Icons.keyboard_arrow_down_rounded),
    items: [
      for (final c in expenseCategories)
        DropdownMenuItem(
          value: c,
          child: Text('${expenseEmoji(c)}  ${expenseCategoryLabel(c)}', overflow: TextOverflow.ellipsis, style: TB.t(13.5)),
        ),
    ],
    onChanged: (v) => v == null ? null : onChanged(v),
  );
}

// ───────────────────────────── Add group expense ─────────────────────────────

Future<void> showAddExpenseSheet(BuildContext context, TripEntity trip) {
  return showAppSheet(
    context,
    title: 'Add group expense',
    builder: (_) => _AddGroupExpense(trip: trip),
  );
}

class _AddGroupExpense extends ConsumerStatefulWidget {
  final TripEntity trip;
  const _AddGroupExpense({required this.trip});

  @override
  ConsumerState<_AddGroupExpense> createState() => _AddGroupExpenseState();
}

class _AddGroupExpenseState extends ConsumerState<_AddGroupExpense> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  String _category = 'food';
  late String _paidBy;
  late Set<String> _included;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final me = ref.read(currentUserIdProvider);
    _paidBy = widget.trip.members.any((m) => m.userId == me) ? me : widget.trip.members.first.userId;
    _included = {for (final m in widget.trip.members) m.userId};
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final amount = _parseAmount(_amount.text);
    if (title.isEmpty) return setState(() => _error = 'What was it for?');
    if (amount <= 0) return setState(() => _error = 'Enter the total amount');
    if (_included.isEmpty) return setState(() => _error = 'Pick at least one person who had this');
    setState(() {
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      // Keep the trip's member order so shares line up predictably.
      final among = [for (final m in widget.trip.members) if (_included.contains(m.userId)) m.userId];
      await ref.read(expensesProvider(widget.trip.id).notifier).addExpense(
            title: title,
            amount: amount,
            category: _category,
            paidBy: _paidBy,
            splitAmong: among,
          );
      navigator.pop();
      if (mounted) showSnack(context, 'Expense added and split');
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserIdProvider);
    final members = widget.trip.members;
    final amount = _parseAmount(_amount.text);
    final count = _included.length;
    final shares = count == 0 ? const <double>[] : BalanceCalculator.splitEqually(amount, count);
    final each = shares.isEmpty ? 0.0 : shares.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('What was it for?'),
        TextField(
          controller: _title,
          autofocus: true,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'e.g. Dinner at the beach shack', counterText: ''),
          onChanged: (_) => setState(() => _error = null),
        ),
        const SizedBox(height: 14),
        const FieldLabel('Total amount'),
        _amountField(_amount, onChanged: (_) => setState(() => _error = null)),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('Category'),
                  _categoryDropdown(_category, (v) => setState(() => _category = v)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('Paid by'),
                  DropdownButtonFormField<String>(
                    value: _paidBy,
                    isExpanded: true,
                    icon: const Icon(Icons.keyboard_arrow_down_rounded),
                    items: [
                      for (final m in members)
                        DropdownMenuItem(
                          value: m.userId,
                          child: Text(
                            m.userId == me ? 'You' : m.displayName,
                            overflow: TextOverflow.ellipsis,
                            style: TB.t(13.5),
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _paidBy = v ?? _paidBy),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Who had this?', style: TB.t(14, weight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text('Select only the friends who were part of it', style: TB.t(11.5, color: TB.muted)),
                ],
              ),
            ),
            TextButton(
              onPressed: () => setState(() {
                _included = _included.length == members.length ? {_paidBy} : {for (final m in members) m.userId};
              }),
              child: Text(
                _included.length == members.length ? 'Only payer' : 'Select all',
                style: TB.t(12, color: TB.blue, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: TB.border),
            borderRadius: BorderRadius.circular(13),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < members.length; i++)
                _DinerRow(
                  name: members[i].userId == me ? '${members[i].displayName} (you)' : members[i].displayName,
                  seed: members[i].userId,
                  selected: _included.contains(members[i].userId),
                  share: _included.contains(members[i].userId) && amount > 0
                      ? shares[_indexAmongIncluded(members[i].userId)]
                      : null,
                  last: i == members.length - 1,
                  onTap: () => setState(() {
                    final id = members[i].userId;
                    _included.contains(id) ? _included.remove(id) : _included.add(id);
                    _error = null;
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: const Color(0xFFE7F7F2), borderRadius: BorderRadius.circular(13)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TOTAL TO SPLIT', style: TB.label(10, color: TB.muted, spacing: 0.6)),
                    const SizedBox(height: 3),
                    Text(TB.money(amount), style: TB.t(16, weight: FontWeight.w800)),
                  ],
                ),
              ),
              const TbIcon('arrow', size: 20, color: TB.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$count ${count == 1 ? 'PERSON' : 'PEOPLE'} · EACH', style: TB.label(10, color: TB.muted, spacing: 0.6)),
                    const SizedBox(height: 3),
                    Text(TB.money(each), style: TB.t(16, weight: FontWeight.w800)),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TB.t(13, color: TB.red, weight: FontWeight.w600)),
        ],
        const SizedBox(height: 18),
        TbPrimaryButton(
          label: count == 0 || amount <= 0
              ? 'Save expense'
              : (count == 1 && _included.contains(_paidBy))
                  ? 'Save expense'
                  : 'Save & request ${TB.money(each)} each',
          loading: _saving,
          onPressed: count == 0 ? null : _save,
        ),
      ],
    );
  }

  int _indexAmongIncluded(String userId) {
    var i = 0;
    for (final m in widget.trip.members) {
      if (!_included.contains(m.userId)) continue;
      if (m.userId == userId) return i;
      i++;
    }
    return 0;
  }
}

class _DinerRow extends StatelessWidget {
  final String name;
  final String seed;
  final bool selected;
  final double? share;
  final bool last;
  final VoidCallback onTap;

  const _DinerRow({
    required this.name,
    required this.seed,
    required this.selected,
    required this.share,
    required this.last,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFF1EDFF) : Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            border: last ? null : const Border(bottom: BorderSide(color: TB.border)),
          ),
          child: Row(
            children: [
              UserAvatar(name: name, seed: seed, size: 32, borderColor: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TB.t(13, weight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      !selected ? 'Not included' : (share == null ? 'Included' : '${TB.money(share!)} share'),
                      style: TB.t(11, color: TB.muted),
                    ),
                  ],
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: selected ? TB.blue : Colors.white,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: selected ? TB.blue : const Color(0xFFCBD1DC)),
                ),
                child: selected ? const Center(child: TbIcon('check', size: 15, color: Colors.white)) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Add personal expense ─────────────────────────────

Future<void> showAddPersonalExpenseSheet(BuildContext context, TripEntity trip) {
  return showAppSheet(
    context,
    title: 'Add my expense',
    subtitle: 'Only you can see this. It comes out of your trip money and is never split.',
    builder: (_) => _AddPersonalExpense(trip: trip),
  );
}

// ───────────────────────────── My trip money ─────────────────────────────

/// "How much money are you taking?" for the current trip. Only you see it.
Future<void> showTripMoneySheet(BuildContext context, TripEntity trip) {
  return showAppSheet(
    context,
    title: 'Money for this trip',
    subtitle: 'How much are you taking? TripBuddy counts down as you spend. Only you can see this.',
    builder: (_) => _TripMoneyForm(trip: trip),
  );
}

class _TripMoneyForm extends ConsumerStatefulWidget {
  final TripEntity trip;
  const _TripMoneyForm({required this.trip});

  @override
  ConsumerState<_TripMoneyForm> createState() => _TripMoneyFormState();
}

class _TripMoneyFormState extends ConsumerState<_TripMoneyForm> {
  late final TextEditingController _amount;
  bool _saving = false;
  String? _error;

  double? get _current => ref.read(myTripMoneyProvider(widget.trip.id));

  @override
  void initState() {
    super.initState();
    final now = _current;
    _amount = TextEditingController(
      text: now == null ? '' : (now == now.roundToDouble() ? now.toStringAsFixed(0) : now.toStringAsFixed(2)),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save({bool remove = false}) async {
    final amount = remove ? null : _parseAmount(_amount.text);
    if (!remove && (amount == null || amount <= 0)) return setState(() => _error = 'Enter how much you are taking');
    setState(() {
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      await ref.read(authProvider.notifier).setTripMoney(widget.trip.id, amount);
      navigator.pop();
      if (mounted) showSnack(context, remove ? 'Trip money removed' : 'Saved. We\'ll count down as you spend.');
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Total money I\'m taking'),
        _amountField(_amount, autofocus: true, onChanged: (_) => setState(() => _error = null)),
        const SizedBox(height: 10),
        Text(
          'Money left = this amount − your own expenses − your share of group bills.',
          style: TB.t(12, color: TB.muted),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TB.t(13, color: TB.red, weight: FontWeight.w600)),
        ],
        const SizedBox(height: 20),
        TbPrimaryButton(label: 'Save', icon: 'check', loading: _saving, onPressed: _saving ? null : _save),
        if (_current != null) ...[
          const SizedBox(height: 6),
          TextButton(
            onPressed: _saving ? null : () => _save(remove: true),
            child: Text('Remove', style: TB.t(13, color: TB.red, weight: FontWeight.w600)),
          ),
        ],
      ],
    );
  }
}

class _AddPersonalExpense extends ConsumerStatefulWidget {
  final TripEntity trip;
  const _AddPersonalExpense({required this.trip});

  @override
  ConsumerState<_AddPersonalExpense> createState() => _AddPersonalExpenseState();
}

class _AddPersonalExpenseState extends ConsumerState<_AddPersonalExpense> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  String _category = 'shopping';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final amount = _parseAmount(_amount.text);
    if (title.isEmpty) return setState(() => _error = 'What was it for?');
    if (amount <= 0) return setState(() => _error = 'Enter the amount');
    setState(() {
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      await ref
          .read(expensesProvider(widget.trip.id).notifier)
          .addPersonalExpense(title: title, amount: amount, category: _category);
      navigator.pop();
      if (mounted) showSnack(context, 'Added to my expenses');
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('What was it for?'),
        TextField(
          controller: _title,
          autofocus: true,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'e.g. Souvenirs, snacks, a cab', counterText: ''),
        ),
        const SizedBox(height: 14),
        const FieldLabel('Amount'),
        _amountField(_amount),
        const SizedBox(height: 14),
        const FieldLabel('Category'),
        _categoryDropdown(_category, (v) => setState(() => _category = v)),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TB.t(13, color: TB.red, weight: FontWeight.w600)),
        ],
        const SizedBox(height: 20),
        TbPrimaryButton(label: 'Save expense', icon: 'check', loading: _saving, onPressed: _save),
      ],
    );
  }
}

// ───────────────────────────── Expense details ─────────────────────────────

Future<void> showExpenseDetailSheet(BuildContext context, {required TripEntity trip, required ExpenseEntity expense}) {
  return showAppSheet(
    context,
    title: expense.isSettlement ? 'Payback' : expense.title,
    builder: (_) => _ExpenseDetail(trip: trip, expense: expense),
  );
}

class _ExpenseDetail extends ConsumerStatefulWidget {
  final TripEntity trip;
  final ExpenseEntity expense;
  const _ExpenseDetail({required this.trip, required this.expense});

  @override
  ConsumerState<_ExpenseDetail> createState() => _ExpenseDetailState();
}

class _ExpenseDetailState extends ConsumerState<_ExpenseDetail> {
  bool _deleting = false;

  Future<void> _delete() async {
    final e = widget.expense;
    final ok = await confirmAction(
      context,
      title: e.isSettlement ? 'Undo this payback?' : 'Delete expense?',
      message: e.isSettlement
          ? 'The balance between these two people will go back to what it was.'
          : '"${e.title}" (${TB.money(e.amount)}) will be removed and balances recalculated.',
      confirmLabel: e.isSettlement ? 'Undo' : 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    final navigator = Navigator.of(context);
    final success = await runGuarded(
      context,
      () => ref.read(expensesProvider(widget.trip.id).notifier).removeExpense(e.id),
      success: e.isSettlement ? 'Payback removed' : 'Expense deleted',
    );
    if (success) {
      navigator.pop();
    } else if (mounted) {
      setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.expense;
    final me = ref.watch(currentUserIdProvider);
    final canDelete = e.isPersonal
        ? e.paidBy == me
        : (e.paidBy == me ||
            e.createdBy == me ||
            widget.trip.isAdmin(me) ||
            (e.isSettlement && e.splits.any((s) => s.userId == me)));
    final payer = e.paidBy == me ? 'You' : e.paidByName;
    final myShare = e.shareOf(me);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TbCard(
          color: const Color(0xFFFFF5CA),
          radius: 16,
          child: Row(
            children: [
              Text(expenseEmoji(e.category), style: const TextStyle(fontSize: 30)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(TB.money(e.amount), style: TB.h(26)),
                    const SizedBox(height: 2),
                    Text(
                      e.isPersonal
                          ? 'Personal · only you can see this'
                          : e.isSettlement
                              ? '$payer paid back ${e.splits.isEmpty ? '' : (e.splits.first.userId == me ? 'you' : e.splits.first.userName)}'
                              : '$payer paid · ${expenseCategoryLabel(e.category)}',
                      style: TB.t(13, color: TB.muted),
                    ),
                    Text(
                      DateFormat('EEE, MMM d · h:mm a').format(e.createdAt),
                      style: TB.t(12, color: TB.faint),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (e.isGroupSpend) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: const Color(0xFFE7F7F2), borderRadius: BorderRadius.circular(13)),
            child: Text(
              e.paidBy == me
                  ? 'You paid ${TB.money(e.amount)}. Your share is ${TB.money(myShare)}, so friends owe you ${TB.money(e.amount - myShare)} for this.'
                  : myShare > 0
                      ? '${e.paidByName} paid ${TB.money(e.amount)}. Your share is ${TB.money(myShare)}.'
                      : "You weren't part of this one.",
              style: TB.t(13, color: TB.navy),
            ),
          ),
          const SizedBox(height: 16),
          FieldLabel('Split between ${e.splitCount} ${e.splitCount == 1 ? 'person' : 'people'}'),
          for (final s in e.splits)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  UserAvatar(name: s.userName, seed: s.userId, size: 34, borderColor: Colors.white),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.userId == me ? 'You' : s.userName,
                      style: TB.t(14, weight: s.userId == me ? FontWeight.w700 : FontWeight.w500),
                    ),
                  ),
                  Text(TB.money(s.amount), style: TB.t(14, weight: FontWeight.w700)),
                ],
              ),
            ),
        ],
        if (canDelete) ...[
          const SizedBox(height: 18),
          TbOutlineButton(
            label: _deleting ? 'Removing…' : (e.isSettlement ? 'Undo payback' : 'Delete expense'),
            icon: 'trash',
            foreground: TB.red,
            onPressed: _deleting ? null : _delete,
          ),
        ],
      ],
    );
  }
}

// ───────────────────────────── Settle up ─────────────────────────────

/// Who you owe, who owes you, and one-tap UPI payments.
Future<void> showSettleUpSheet(BuildContext context, TripEntity trip) {
  return showAppSheet(
    context,
    title: 'Settle up',
    subtitle: 'The fewest payments that make everyone even.',
    builder: (_) => _SettleUp(trip: trip),
  );
}

class _SettleUp extends ConsumerWidget {
  final TripEntity trip;
  const _SettleUp({required this.trip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserIdProvider);
    final summary = ref.watch(moneySummaryProvider(trip.id));
    final iOwe = summary.debtsFrom(me);
    final owedToMe = summary.debtsTo(me);
    final others = summary.debts.where((d) => d.fromUserId != me && d.toUserId != me).toList();

    if (summary.debts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            const Text('🎉', style: TextStyle(fontSize: 42)),
            const SizedBox(height: 8),
            Text('Everyone is settled up', style: TB.h(19)),
            const SizedBox(height: 4),
            Text('No one owes anything right now.', style: TB.t(13, color: TB.muted)),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (iOwe.isNotEmpty) ...[
          const TbDateLabel('You need to pay', color: TB.red),
          for (final d in iOwe) _DebtRow(trip: trip, debt: d, mode: _DebtMode.iPay),
        ],
        if (owedToMe.isNotEmpty) ...[
          const TbDateLabel('Friends owe you', color: TB.green),
          for (final d in owedToMe) _DebtRow(trip: trip, debt: d, mode: _DebtMode.theyPayMe),
        ],
        if (others.isNotEmpty) ...[
          const TbDateLabel('Between others'),
          for (final d in others) _DebtRow(trip: trip, debt: d, mode: _DebtMode.others),
        ],
      ],
    );
  }
}

enum _DebtMode { iPay, theyPayMe, others }

Future<void> _recordPayback(WidgetRef ref, TripEntity trip, BalanceEntry d) {
  return ref.read(expensesProvider(trip.id).notifier).settleDebt(
        fromUserId: d.fromUserId,
        fromUserName: d.fromUserName,
        toUserId: d.toUserId,
        toUserName: d.toUserName,
        amount: d.amount,
      );
}

class _DebtRow extends ConsumerWidget {
  final TripEntity trip;
  final BalanceEntry debt;
  final _DebtMode mode;
  const _DebtRow({required this.trip, required this.debt, required this.mode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final other = mode == _DebtMode.iPay ? debt.toUserId : debt.fromUserId;
    final otherName = mode == _DebtMode.iPay ? debt.toUserName : debt.fromUserName;
    final me = ref.watch(currentUserProvider);

    final String text = switch (mode) {
      _DebtMode.iPay => 'You pay $otherName',
      _DebtMode.theyPayMe => '$otherName pays you',
      _DebtMode.others => '${debt.fromUserName} pays ${debt.toUserName}',
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TbCard(
        radius: 14,
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
        child: Row(
          children: [
            UserAvatar(name: otherName, seed: other, size: 36, borderColor: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TB.t(13.5, weight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    TB.money(debt.amount),
                    style: TB.t(
                      13,
                      weight: FontWeight.w800,
                      color: mode == _DebtMode.iPay ? TB.red : (mode == _DebtMode.theyPayMe ? TB.green : TB.muted),
                    ),
                  ),
                ],
              ),
            ),
            if (mode == _DebtMode.iPay)
              _SmallButton(
                label: 'Pay',
                icon: 'qr',
                onTap: () {
                  final member = trip.member(debt.toUserId);
                  showUpiPaySheet(
                    context,
                    payeeId: debt.toUserId,
                    payeeName: debt.toUserName,
                    upiId: member?.user?.upiId,
                    amount: debt.amount,
                    note: 'TripBuddy · ${trip.name}',
                    onMarkPaid: () => _recordPayback(ref, trip, debt),
                  );
                },
              )
            else if (mode == _DebtMode.theyPayMe) ...[
              _SmallButton(
                label: 'My QR',
                icon: 'qr',
                onTap: () => showUpiPaySheet(
                  context,
                  payeeId: me?.id ?? '',
                  payeeName: me?.displayName ?? 'You',
                  upiId: me?.upiId,
                  amount: debt.amount,
                  isMe: true,
                ),
              ),
              const SizedBox(width: 6),
              _SmallButton(
                label: 'Got it',
                icon: 'check',
                filled: false,
                onTap: () async {
                  final ok = await confirmAction(
                    context,
                    title: 'Mark as received?',
                    message: '${debt.fromUserName} paid you ${TB.money(debt.amount)}. This updates everyone\'s balance.',
                    confirmLabel: 'Received',
                  );
                  if (ok && context.mounted) {
                    await runGuarded(context, () => _recordPayback(ref, trip, debt), success: 'Payment recorded');
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  final String label;
  final String icon;
  final VoidCallback onTap;
  final bool filled;
  const _SmallButton({required this.label, required this.icon, required this.onTap, this.filled = true});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? TB.blue : Colors.white,
      shape: StadiumBorder(side: filled ? BorderSide.none : const BorderSide(color: TB.border, width: 1.5)),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TbIcon(icon, size: 15, color: filled ? Colors.white : TB.green),
              const SizedBox(width: 5),
              Text(label, style: TB.t(12, color: filled ? Colors.white : TB.green, weight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Everyone's balances ─────────────────────────────

/// Transparent per-person table: paid for the group, their share, and net.
Future<void> showBalancesSheet(BuildContext context, TripEntity trip) {
  return showAppSheet(
    context,
    title: 'Everyone\'s balance',
    subtitle: 'Paid for the group minus their share. Green is owed money, red owes.',
    builder: (_) => _Balances(trip: trip, opener: context),
  );
}

class _Balances extends ConsumerWidget {
  final TripEntity trip;
  final BuildContext opener;
  const _Balances({required this.trip, required this.opener});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserIdProvider);
    final expenses = ref.watch(expensesProvider(trip.id)).valueOrNull ?? const <ExpenseEntity>[];
    final shared = expenses.where((e) => !e.isPersonal).toList();
    final spend = shared.where((e) => !e.isSettlement).toList();
    final net = BalanceCalculator.netBalances(shared);
    final summary = MoneySummary.of(expenses, me, trip.memberNames);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final m in trip.members)
          Builder(builder: (context) {
            final paid = spend.where((e) => e.paidBy == m.userId).fold<double>(0, (s, e) => s + e.amount);
            final share = spend.fold<double>(0, (s, e) => s + e.shareOf(m.userId));
            // Paybacks: money this person sent minus money they received.
            final paidBack = shared
                .where((e) => e.isSettlement)
                .fold<double>(0, (s, e) => s + e.netFor(m.userId));
            final balance = net[m.userId] ?? 0;
            final settled = balance.abs() < 0.01;
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: TB.border))),
              child: Row(
                children: [
                  UserAvatar(name: m.displayName, seed: m.userId, size: 36, borderColor: Colors.white),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.userId == me ? '${m.displayName} (you)' : m.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TB.t(13.5, weight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Paid ${TB.money(paid)} · Share ${TB.money(share)}'
                          '${paidBack.abs() < 0.01 ? '' : (paidBack > 0 ? ' · Paid back ${TB.money(paidBack)}' : ' · Got back ${TB.money(-paidBack)}')}',
                          style: TB.t(11.5, color: TB.muted),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        settled ? 'Settled' : TB.money(balance, sign: true),
                        style: TB.t(14, weight: FontWeight.w800, color: settled ? TB.muted : (balance > 0 ? TB.green : TB.red)),
                      ),
                      Text(
                        settled ? 'even' : (balance > 0 ? 'gets back' : 'owes'),
                        style: TB.t(11, color: TB.faint),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        const SizedBox(height: 16),
        TbPrimaryButton(
          label: summary.debts.isEmpty ? 'Done' : 'Settle up',
          onPressed: () {
            Navigator.pop(context);
            if (summary.debts.isNotEmpty && opener.mounted) showSettleUpSheet(opener, trip);
          },
        ),
      ],
    );
  }
}
