import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../domain/balance_calculator.dart';
import '../../domain/expense_entity.dart';
import '../providers/expense_provider.dart';

const expenseCategories = ['food', 'transport', 'stay', 'activity', 'shopping', 'other'];

String expenseCategoryLabel(String c) {
  if (c == 'settlement') return 'Settlements';
  if (c.isEmpty) return 'Other';
  return c[0].toUpperCase() + c.substring(1);
}

/// Accepts up to 8 digits with an optional 2-digit decimal part.
class _AmountFormatter extends TextInputFormatter {
  static final _valid = RegExp(r'^\d{0,8}(\.\d{0,2})?$');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text.replaceAll(',', '.');
    if (!_valid.hasMatch(text)) return oldValue;
    return newValue.copyWith(text: text);
  }
}

// ── Add expense ──────────────────────────────────────────────────────────────

Future<void> showAddExpenseSheet(BuildContext context, TripEntity trip) {
  return showAppSheet(
    context,
    title: 'Add expense',
    subtitle: 'Split equally between the people you pick.',
    builder: (_) => _AddExpenseForm(tripId: trip.id, fallback: trip),
  );
}

class _AddExpenseForm extends ConsumerStatefulWidget {
  final String tripId;
  final TripEntity fallback;
  const _AddExpenseForm({required this.tripId, required this.fallback});

  @override
  ConsumerState<_AddExpenseForm> createState() => _AddExpenseFormState();
}

class _AddExpenseFormState extends ConsumerState<_AddExpenseForm> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _title = TextEditingController();
  String _category = 'food';
  String? _paidBy;
  Set<String>? _splitAmong;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    super.dispose();
  }

  double get _amountValue => double.tryParse(_amount.text) ?? 0;

  Future<void> _save(List<TripMemberEntity> members) async {
    if (!_formKey.currentState!.validate()) return;
    final split = _splitAmong!;
    if (split.isEmpty) {
      showSnack(context, 'Pick at least one person to split with', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      // Keep the member order stable so leftover paise go to the same people.
      final ordered = [for (final m in members) if (split.contains(m.userId)) m.userId];
      await ref.read(expensesProvider(widget.tripId).notifier).addExpense(
            title: _title.text.trim(),
            amount: _amountValue,
            category: _category,
            paidBy: _paidBy!,
            splitAmong: ordered,
          );
      if (mounted) {
        Navigator.pop(context);
        showSnack(context, 'Expense added');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, friendlyError(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final uid = ref.watch(currentUserIdProvider);
    final trip = ref.watch(tripByIdProvider(widget.tripId)) ?? widget.fallback;
    final members = trip.members;
    final memberIds = members.map((m) => m.userId).toSet();

    _paidBy ??= memberIds.contains(uid) ? uid : (members.isNotEmpty ? members.first.userId : uid);
    _splitAmong ??= {...memberIds};
    // Drop anyone who left while the sheet was open.
    _splitAmong!.removeWhere((id) => !memberIds.contains(id));

    final split = _splitAmong!;
    final shares = split.isEmpty ? const <double>[] : BalanceCalculator.splitEqually(_amountValue, split.length);
    final allSelected = split.length == members.length;

    String preview;
    if (_amountValue <= 0 || split.isEmpty) {
      preview = split.isEmpty ? 'Pick who to split with' : '${AppFormatters.plural(split.length, 'person', 'people')} selected';
    } else if (shares.first == shares.last) {
      preview = '${AppFormatters.currency(shares.first)} each · ${AppFormatters.plural(split.length, 'person', 'people')}';
    } else {
      preview = '≈ ${AppFormatters.currency(shares.last)} each · ${AppFormatters.plural(split.length, 'person', 'people')}';
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [_AmountFormatter()],
            textAlign: TextAlign.center,
            style: AppTypography.amountLarge.copyWith(color: p.textPrimary),
            validator: (v) {
              final value = double.tryParse(v ?? '') ?? 0;
              if (value <= 0) return 'Enter an amount';
              return null;
            },
            decoration: InputDecoration(
              hintText: '0',
              hintStyle: AppTypography.amountLarge.copyWith(color: p.textTertiary),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 18, right: 4),
                child: Text('₹', style: AppTypography.amountMedium.copyWith(color: p.textSecondary)),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
              suffixIcon: const SizedBox(width: 36),
              contentPadding: const EdgeInsets.symmetric(vertical: 18),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'What was it for?' : null,
            decoration: const InputDecoration(
              labelText: 'What for',
              hintText: 'e.g. Dinner at Glenary\'s',
              prefixIcon: Icon(Icons.receipt_long_outlined),
            ),
          ),
          const SizedBox(height: 16),
          const FieldLabel('Category'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in expenseCategories)
                ChoiceChip(
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                  avatar: Icon(AppColors.getCategoryIcon(c), size: 16, color: AppColors.getCategoryColor(c)),
                  label: Text(expenseCategoryLabel(c)),
                  selectedColor: AppColors.getCategoryColor(c).withValues(alpha: p.isDark ? 0.28 : 0.16),
                  side: BorderSide(color: _category == c ? AppColors.getCategoryColor(c) : p.border),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const FieldLabel('Paid by'),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final m in members)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      selected: _paidBy == m.userId,
                      onSelected: (_) => setState(() => _paidBy = m.userId),
                      avatar: UserAvatar(name: m.displayName, seed: m.userId, size: 24),
                      label: Text(m.userId == uid ? 'You' : AppFormatters.firstName(m.displayName)),
                      showCheckmark: false,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(child: FieldLabel('Split between')),
              TextButton(
                onPressed: () => setState(() {
                  if (allSelected) {
                    split
                      ..clear()
                      ..add(_paidBy!);
                  } else {
                    split.addAll(memberIds);
                  }
                }),
                child: Text(allSelected ? 'Only payer' : 'Everyone'),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in members)
                FilterChip(
                  selected: split.contains(m.userId),
                  onSelected: (on) => setState(() => on ? split.add(m.userId) : split.remove(m.userId)),
                  avatar: UserAvatar(name: m.displayName, seed: m.userId, size: 24),
                  label: Text(m.userId == uid ? 'You' : AppFormatters.firstName(m.displayName)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.call_split_rounded, size: 18, color: p.textSecondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(preview, style: AppTypography.bodyMedium.copyWith(color: p.textPrimary)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          GradientButton(
            text: 'Add expense',
            icon: Icons.check_rounded,
            isLoading: _saving,
            onPressed: () => _save(members),
          ),
        ],
      ),
    );
  }
}

// ── Expense detail ───────────────────────────────────────────────────────────

Future<void> showExpenseDetailSheet(
  BuildContext context, {
  required TripEntity trip,
  required ExpenseEntity expense,
}) {
  return showAppSheet(
    context,
    title: expense.title,
    subtitle: '${AppFormatters.dateWithDay(expense.createdAt)} · ${AppFormatters.time(expense.createdAt)}',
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
      title: e.isSettlement ? 'Undo this settlement?' : 'Delete expense?',
      message: e.isSettlement
          ? 'The balance between these two people will go back to what it was.'
          : '"${e.title}" (${AppFormatters.currency(e.amount)}) will be removed and balances recalculated.',
      confirmLabel: e.isSettlement ? 'Undo' : 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    final navigator = Navigator.of(context);
    final success = await runGuarded(
      context,
      () => ref.read(expensesProvider(widget.trip.id).notifier).removeExpense(e.id),
      success: e.isSettlement ? 'Settlement removed' : 'Expense deleted',
    );
    if (success) {
      navigator.pop();
    } else if (mounted) {
      setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final e = widget.expense;
    final uid = ref.watch(currentUserIdProvider);
    final color = AppColors.getCategoryColor(e.category);
    final canDelete = e.paidBy == uid ||
        e.createdBy == uid ||
        widget.trip.isAdmin(uid) ||
        (e.isSettlement && e.splits.any((s) => s.userId == uid));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withValues(alpha: p.isDark ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(AppColors.getCategoryIcon(e.category), color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppFormatters.currency(e.amount),
                      style: AppTypography.amountMedium.copyWith(color: p.textPrimary),
                    ),
                    Text(
                      '${e.paidBy == uid ? 'You' : e.paidByName} paid · ${expenseCategoryLabel(e.category)}',
                      style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FieldLabel(e.isSettlement ? 'Paid to' : 'Split between'),
        for (final s in e.splits)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                UserAvatar(name: s.userName, seed: s.userId, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.userId == uid ? 'You' : s.userName,
                    style: AppTypography.bodyMedium.copyWith(
                      color: p.textPrimary,
                      fontWeight: s.userId == uid ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  AppFormatters.currency(s.amount),
                  style: AppTypography.labelLarge.copyWith(color: p.textPrimary),
                ),
              ],
            ),
          ),
        if (canDelete) ...[
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _deleting ? null : _delete,
            icon: _deleting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.delete_outline_rounded),
            label: Text(e.isSettlement ? 'Undo settlement' : 'Delete expense'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ],
      ],
    );
  }
}
