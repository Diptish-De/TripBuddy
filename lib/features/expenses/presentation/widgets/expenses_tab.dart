import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/async_content.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/playful.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../domain/expense_entity.dart';
import '../providers/expense_provider.dart';
import 'expense_sheets.dart';

class ExpensesTab extends ConsumerWidget {
  final TripEntity trip;
  const ExpensesTab({super.key, required this.trip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(expensesProvider(trip.id));
    final notifier = ref.read(expensesProvider(trip.id).notifier);
    final uid = ref.watch(currentUserIdProvider);

    return AsyncContent<List<ExpenseEntity>>(
        value: async,
        onRetry: notifier.refresh,
        builder: (expenses) {
          Future<void> onRefresh() => pullRefresh(context, () => notifier.refresh(throwOnError: true));

          if (expenses.isEmpty) {
            return RefreshIndicator(
              onRefresh: onRefresh,
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: EmptyState(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'No expenses yet',
                      subtitle: 'Add what you spend and TripBuddy works out who owes whom — no spreadsheets.',
                      actionLabel: 'Add first expense',
                      onAction: () => showAddExpenseSheet(context, trip),
                      color: AppColors.success,
                    ),
                  ),
                ),
              ),
            );
          }

          final balances = ref.watch(balancesProvider(trip.id));
          final spending = expenses.where((e) => !e.isSettlement).toList();

          // Group by day (newest first — the list is already sorted).
          final groups = <DateTime, List<ExpenseEntity>>{};
          for (final e in expenses) {
            groups.putIfAbsent(AppFormatters.dateOnly(e.createdAt), () => []).add(e);
          }

          return RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              children: [
                _SummaryCard(expenses: expenses, spending: spending, uid: uid),
                const SizedBox(height: 18),
                _SettleUpSection(trip: trip, balances: balances, uid: uid),
                if (spending.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _CategoryBreakdown(spending: spending),
                ],
                const SizedBox(height: 22),
                for (final entry in groups.entries) ...[
                  _DayHeader(day: entry.key, expenses: entry.value),
                  for (final e in entry.value)
                    _ExpenseTile(
                      expense: e,
                      uid: uid,
                      onTap: () => showExpenseDetailSheet(context, trip: trip, expense: e),
                    ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          );
        },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final List<ExpenseEntity> expenses;
  final List<ExpenseEntity> spending;
  final String uid;

  const _SummaryCard({required this.expenses, required this.spending, required this.uid});

  @override
  Widget build(BuildContext context) {
    final total = spending.fold<double>(0, (s, e) => s + e.amount);
    final myShare = spending.fold<double>(0, (s, e) => s + e.shareOf(uid));
    final iPaid = spending.where((e) => e.paidBy == uid).fold<double>(0, (s, e) => s + e.amount);
    final net = expenses.fold<double>(0, (s, e) => s + e.netFor(uid));

    final String netLabel;
    final String netValue;
    final IconData netIcon;
    if (net > 0.009) {
      netLabel = "You're owed";
      netValue = AppFormatters.currency(net);
      netIcon = Icons.trending_up_rounded;
    } else if (net < -0.009) {
      netLabel = 'You owe';
      netValue = AppFormatters.currency(-net);
      netIcon = Icons.trending_down_rounded;
    } else {
      netLabel = 'Your balance';
      netValue = 'All settled';
      netIcon = Icons.check_circle_outline_rounded;
    }

    return PlayCard(
      gradient: AppColors.primaryGradient,
      sticker: true,
      radius: 24,
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned(right: 18, top: 16, child: _Confetti(color: AppColors.sun, size: 12)),
          const Positioned(right: 54, top: 34, child: _Confetti(color: AppColors.coral, size: 8)),
          const Positioned(right: 30, top: 58, child: _Confetti(color: AppColors.mint, size: 9)),
          Positioned(
            right: -26,
            bottom: -30,
            child: Icon(Icons.account_balance_wallet_rounded, size: 120, color: Colors.white.withValues(alpha: 0.08)),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TOTAL TRIP SPEND',
            style: AppTypography.overline.copyWith(color: AppColors.butter),
          ),
          const SizedBox(height: 4),
          Text(
            AppFormatters.currency(total),
            style: AppTypography.amountLarge.copyWith(color: Colors.white),
          ),
          Text(
            '${AppFormatters.plural(spending.length, 'expense')}'
            '${myShare > 0 ? ' · your share ${AppFormatters.currency(myShare)}' : ''}',
            style: AppTypography.bodySmall.copyWith(color: Colors.white.withValues(alpha: 0.9)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatBox(
                  icon: Icons.payments_outlined,
                  label: 'You paid',
                  value: AppFormatters.currency(iPaid),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatBox(icon: netIcon, label: netLabel, value: netValue),
              ),
            ],
          ),
        ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Confetti extends StatelessWidget {
  final Color color;
  final double size;
  const _Confetti({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.ink.withValues(alpha: 0.5), width: 1.2),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _StatBox({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.white),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTypography.caption.copyWith(color: Colors.white.withValues(alpha: 0.85))),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: AppTypography.labelLarge.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _SettleUpSection extends ConsumerWidget {
  final TripEntity trip;
  final List<BalanceEntry> balances;
  final String uid;

  const _SettleUpSection({required this.trip, required this.balances, required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;

    if (balances.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: p.isDark ? 0.14 : 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.celebration_rounded, color: AppColors.success),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Everyone is settled up!',
                style: AppTypography.labelLarge.copyWith(color: p.textPrimary),
              ),
            ),
          ],
        ),
      );
    }

    // Put rows involving me first.
    final sorted = [...balances]..sort((a, b) {
        int score(BalanceEntry e) => (e.fromUserId == uid || e.toUserId == uid) ? 0 : 1;
        return score(a).compareTo(score(b));
      });
    final iAmAdmin = trip.isAdmin(uid);

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.handshake_outlined, size: 20, color: AppColors.categorySettlement),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Settle up',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headlineSmall.copyWith(color: p.textPrimary),
                ),
              ),
              Text(
                AppFormatters.plural(balances.length, 'payment'),
                style: AppTypography.caption.copyWith(color: p.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'The fewest payments to square everyone up.',
            style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: 8),
          for (final b in sorted)
            _BalanceRow(
              entry: b,
              uid: uid,
              canSettle: iAmAdmin || b.fromUserId == uid || b.toUserId == uid,
              onSettle: () async {
                final from = b.fromUserId == uid ? 'You' : b.fromUserName;
                final to = b.toUserId == uid ? 'you' : b.toUserName;
                final ok = await confirmAction(
                  context,
                  title: 'Mark as paid?',
                  message: '$from paid $to ${AppFormatters.currency(b.amount)}. '
                      'This records a settlement that everyone can see.',
                  confirmLabel: 'Mark paid',
                );
                if (!ok || !context.mounted) return;
                await runGuarded(
                  context,
                  () => ref.read(expensesProvider(trip.id).notifier).settleDebt(
                        fromUserId: b.fromUserId,
                        fromUserName: b.fromUserName,
                        toUserId: b.toUserId,
                        toUserName: b.toUserName,
                        amount: b.amount,
                      ),
                  success: 'Settlement recorded',
                );
              },
            ),
        ],
      ),
    );
  }
}

class _BalanceRow extends StatelessWidget {
  final BalanceEntry entry;
  final String uid;
  final bool canSettle;
  final VoidCallback onSettle;

  const _BalanceRow({required this.entry, required this.uid, required this.canSettle, required this.onSettle});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final iOwe = entry.fromUserId == uid;
    final owedToMe = entry.toUserId == uid;
    final from = iOwe ? 'You' : AppFormatters.firstName(entry.fromUserName);
    final to = owedToMe ? 'you' : AppFormatters.firstName(entry.toUserName);
    final amountColor = iOwe ? AppColors.error : (owedToMe ? AppColors.success : p.textPrimary);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          UserAvatar(name: entry.fromUserName, seed: entry.fromUserId, size: 34),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Icon(Icons.arrow_forward_rounded, size: 16, color: p.textTertiary),
          ),
          UserAvatar(name: entry.toUserName, seed: entry.toUserId, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: from, style: const TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(text: iOwe ? ' owe ' : ' owes ', style: TextStyle(color: p.textSecondary)),
                      TextSpan(text: to, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium.copyWith(color: p.textPrimary),
                ),
                Text(
                  AppFormatters.currency(entry.amount),
                  style: AppTypography.labelLarge.copyWith(color: amountColor, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          if (canSettle)
            OutlinedButton(
              onPressed: onSettle,
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                foregroundColor: AppColors.categorySettlement,
                side: BorderSide(color: AppColors.categorySettlement.withValues(alpha: 0.6)),
              ),
              child: const Text('Settle'),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _CategoryBreakdown extends StatelessWidget {
  final List<ExpenseEntity> spending;
  const _CategoryBreakdown({required this.spending});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final byCat = <String, double>{};
    for (final e in spending) {
      byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
    }
    final total = byCat.values.fold<double>(0, (s, v) => s + v);
    if (total <= 0) return const SizedBox.shrink();
    final entries = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Where the money went', style: AppTypography.headlineSmall.copyWith(color: p.textPrimary)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  for (final e in entries)
                    Expanded(
                      flex: ((e.value / total) * 1000).round().clamp(1, 1000),
                      child: Container(color: AppColors.getCategoryColor(e.key)),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              for (final e in entries)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.getCategoryColor(e.key),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${expenseCategoryLabel(e.key)} ',
                      style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
                    ),
                    Text(
                      '${(e.value / total * 100).round()}%',
                      style: AppTypography.labelSmall.copyWith(color: p.textPrimary, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _DayHeader extends StatelessWidget {
  final DateTime day;
  final List<ExpenseEntity> expenses;
  const _DayHeader({required this.day, required this.expenses});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final total = expenses.where((e) => !e.isSettlement).fold<double>(0, (s, e) => s + e.amount);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Row(
        children: [
          Text(
            AppFormatters.relativeDay(day).toUpperCase(),
            style: AppTypography.overline.copyWith(color: p.textTertiary),
          ),
          const Spacer(),
          if (total > 0)
            Text(
              AppFormatters.currency(total),
              style: AppTypography.caption.copyWith(color: p.textTertiary, fontWeight: FontWeight.w600),
            ),
        ],
      ),
    );
  }
}

class _ExpenseTile extends StatelessWidget {
  final ExpenseEntity expense;
  final String uid;
  final VoidCallback onTap;

  const _ExpenseTile({required this.expense, required this.uid, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final e = expense;
    final color = AppColors.getCategoryColor(e.category);
    final payer = e.paidBy == uid ? 'You' : AppFormatters.firstName(e.paidByName);

    String subtitle;
    String? hint;
    Color? hintColor;
    if (e.isSettlement) {
      subtitle = 'Settlement · ${AppFormatters.time(e.createdAt)}';
    } else {
      final n = e.splits.length;
      subtitle = '$payer paid · ${n == 1 ? 'for 1 person' : 'split $n ways'}';
      final net = e.netFor(uid);
      final involved = e.paidBy == uid || e.shareOf(uid) > 0;
      if (!involved) {
        hint = 'not involved';
        hintColor = p.textTertiary;
      } else if (net > 0.009) {
        hint = 'you lent ${AppFormatters.currency(net)}';
        hintColor = AppColors.success;
      } else if (net < -0.009) {
        hint = 'you owe ${AppFormatters.currency(-net)}';
        hintColor = AppColors.error;
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: e.isSettlement ? color.withValues(alpha: p.isDark ? 0.10 : 0.06) : p.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: e.isSettlement ? color.withValues(alpha: 0.35) : p.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: p.isDark ? 0.2 : 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(AppColors.getCategoryIcon(e.category), color: color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLarge.copyWith(color: p.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      AppFormatters.currency(e.amount),
                      style: AppTypography.labelLarge.copyWith(
                        color: e.isSettlement ? color : p.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (hint != null)
                      Text(hint, style: AppTypography.caption.copyWith(color: hintColor)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
