import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/design/tb.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../guide/guide_screen.dart';
import '../../../payments/upi.dart';
import '../../../shell/shell_providers.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../../trips/presentation/screens/trip_tab.dart';
import '../../../trips/presentation/widgets/trip_sheets.dart';
import '../../domain/expense_entity.dart';
import '../../domain/money_summary.dart';
import '../providers/expense_provider.dart';
import '../widgets/expense_sheets.dart';

enum _Scope { group, mine }

/// "Expenses" tab for the current trip: group vs. personal spending, your
/// balance, friends' UPI QRs and every expense.
class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(currentTripProvider);
    if (trip == null) return const TripTab();
    return _Expenses(trip: trip);
  }
}

class _Expenses extends ConsumerStatefulWidget {
  final TripEntity trip;
  const _Expenses({required this.trip});

  @override
  ConsumerState<_Expenses> createState() => _ExpensesState();
}

class _ExpensesState extends ConsumerState<_Expenses> {
  _Scope _scope = _Scope.group;
  String _filter = 'all';

  TripEntity get trip => widget.trip;

  static const _filters = [
    ('all', 'All'),
    ('food', 'Food'),
    ('transport', 'Travel'),
    ('stay', 'Stay'),
    ('activity', 'Fun'),
    ('shopping', 'Shopping'),
    ('other', 'Other'),
  ];

  bool _matches(ExpenseEntity e) => _filter == 'all' || e.category == _filter;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(expensesProvider(trip.id));
    final notifier = ref.read(expensesProvider(trip.id).notifier);
    final me = ref.watch(currentUserIdProvider);
    final summary = ref.watch(moneySummaryProvider(trip.id));
    final expenses = async.valueOrNull ?? const <ExpenseEntity>[];

    return TbDotted(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => pullRefresh(context, () async {
            await notifier.refresh(throwOnError: true);
            await ref.read(tripsProvider.notifier).refresh(throwOnError: true);
          }),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
            children: [
              TbPageHeader(
                eyebrow: trip.name,
                title: 'Expenses',
                action: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TbRoundButton(
                      icon: 'help',
                      tooltip: 'How it works',
                      bordered: true,
                      onTap: () => openGuide(context),
                    ),
                    const SizedBox(width: 8),
                    TbPrimaryIconButton(
                      tooltip: _scope == _Scope.group ? 'Add group expense' : 'Add my expense',
                      onTap: () => _scope == _Scope.group
                          ? showAddExpenseSheet(context, trip)
                          : showAddPersonalExpenseSheet(context, trip),
                    ),
                  ],
                ),
              ),
              TbScopeSwitch<_Scope>(
                options: const [
                  (_Scope.group, 'Group expenses', 'users'),
                  (_Scope.mine, 'My expenses', 'user'),
                ],
                selected: _scope,
                onChanged: (s) => setState(() => _scope = s),
              ),
              const SizedBox(height: 14),
              if (_scope == _Scope.group) ...[
                _BalanceCard(trip: trip, summary: summary),
                _GroupTotals(summary: summary),
                TbSectionTitle(
                  eyebrow: 'Trip group',
                  title: 'Friends & payments',
                  actionLabel: 'Invite',
                  actionIcon: const TbIcon('plus', size: 15, color: TB.blue),
                  onAction: () => showInviteSheet(context, trip),
                ),
                _FriendStrip(trip: trip, summary: summary),
                TbFilterTabs<String>(
                  options: _filters,
                  selected: _filter,
                  onChanged: (f) => setState(() => _filter = f),
                ),
              ] else
                _MyMoneyCard(trip: trip, summary: summary),
              if (async.isLoading && !async.hasValue)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (async.hasError && !async.hasValue)
                _Message(
                  emoji: '📡',
                  title: "Couldn't load expenses",
                  body: 'Check your connection and pull down to try again.',
                  action: 'Retry',
                  onAction: notifier.refresh,
                )
              else if (_scope == _Scope.group)
                ..._groupList(expenses, me)
              else
                ..._myList(expenses, me),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _groupList(List<ExpenseEntity> all, String me) {
    final list = all.where((e) => !e.isPersonal && (_filter == 'all' || (_matches(e) && !e.isSettlement))).toList();
    if (list.isEmpty) {
      return [
        _Message(
          emoji: '🧾',
          title: _filter == 'all' ? 'No group expenses yet' : 'Nothing in this category',
          body: 'Add a bill, pick who was part of it, and TripBuddy splits it fairly.',
          action: 'Add group expense',
          onAction: () => showAddExpenseSheet(context, trip),
        ),
      ];
    }
    final widgets = <Widget>[];
    DateTime? day;
    var index = 0;
    for (final e in list) {
      final d = AppFormatters.dateOnly(e.createdAt);
      if (d != day) {
        final label = _dayLabel(d);
        widgets.add(TbDateLabel(day == null ? 'Group activity · $label' : label));
        day = d;
        index = 0;
      }
      widgets.add(_ExpenseRow(
        emoji: expenseEmoji(e.category),
        title: e.title,
        meta: _groupMeta(e, me),
        amount: TB.money(e.amount),
        note: _groupNote(e, me),
        noteColor: _noteColor(e, me),
        alt: index.isOdd,
        onTap: () => showExpenseDetailSheet(context, trip: trip, expense: e),
      ));
      index++;
    }
    return widgets;
  }

  List<Widget> _myList(List<ExpenseEntity> all, String me) {
    final personal = all.where((e) => e.isPersonal && e.paidBy == me).toList();
    final shares = all.where((e) => e.isGroupSpend && e.shareOf(me) > 0).toList();
    final widgets = <Widget>[const TbDateLabel('Things only I paid for')];
    if (personal.isEmpty) {
      widgets.add(_Message(
        emoji: '🛍️',
        title: 'Nothing here yet',
        body: 'Add snacks, souvenirs, a cab… anything you pay just for yourself. Only you can see these.',
        action: 'Add my expense',
        onAction: () => showAddPersonalExpenseSheet(context, trip),
      ));
    } else {
      for (var i = 0; i < personal.length; i++) {
        final e = personal[i];
        widgets.add(_ExpenseRow(
          emoji: expenseEmoji(e.category),
          title: e.title,
          meta: 'Only you · ${DateFormat('MMM d').format(e.createdAt)}',
          amount: TB.money(e.amount),
          note: 'Mine',
          noteColor: TB.muted,
          alt: i.isOdd,
          onTap: () => showExpenseDetailSheet(context, trip: trip, expense: e),
        ));
      }
    }
    widgets.add(const TbDateLabel('My share of group bills · added automatically', color: TB.blue));
    if (shares.isEmpty) {
      widgets.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text('Your share of group bills will appear here automatically.', style: TB.t(13, color: TB.muted)),
      ));
    } else {
      for (var i = 0; i < shares.length; i++) {
        final e = shares[i];
        final payer = e.paidBy == me ? 'your' : "${e.paidByName.split(' ').first}'s";
        widgets.add(_ExpenseRow(
          emoji: expenseEmoji(e.category),
          title: '${e.title} share',
          meta: 'From $payer ${TB.money(e.amount)} bill',
          amount: TB.money(e.shareOf(me)),
          note: 'My share',
          noteColor: TB.blue,
          alt: i.isOdd,
          onTap: () => showExpenseDetailSheet(context, trip: trip, expense: e),
        ));
      }
    }
    return widgets;
  }

  String _groupMeta(ExpenseEntity e, String me) {
    if (e.isSettlement) return 'Payback · settles a balance';
    final payer = e.paidBy == me ? 'you' : e.paidByName.split(' ').first;
    final n = e.splitCount;
    final everyone = n == trip.members.length && n > 1;
    final split = n <= 1 ? 'for 1 person' : (everyone ? 'split $n ways' : 'split between $n');
    return 'Paid by $payer · $split';
  }

  String _groupNote(ExpenseEntity e, String me) {
    if (e.isSettlement) {
      if (e.paidBy == me) return 'You paid back';
      if (e.splits.any((s) => s.userId == me)) return 'Paid to you';
      return 'Payback';
    }
    final share = e.shareOf(me);
    if (e.paidBy == me) {
      final lent = e.amount - share;
      return lent > 0.009 ? 'You lent ${TB.money(lent)}' : 'You paid';
    }
    return share > 0 ? 'Your share ${TB.money(share)}' : 'Not in this one';
  }

  Color _noteColor(ExpenseEntity e, String me) {
    if (e.isSettlement) return TB.muted;
    if (e.paidBy == me) return TB.green;
    return e.shareOf(me) > 0 ? TB.muted : TB.faint;
  }

  static String _dayLabel(DateTime d) {
    final today = AppFormatters.dateOnly(DateTime.now());
    if (d == today) return 'Today';
    if (d == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('EEE, MMM d').format(d);
  }
}

// ───────────────────────────── Balance card ─────────────────────────────

class _BalanceCard extends StatelessWidget {
  final TripEntity trip;
  final MoneySummary summary;
  const _BalanceCard({required this.trip, required this.summary});

  @override
  Widget build(BuildContext context) {
    final b = summary.balance;
    final settled = b.abs() < 0.01;
    final sub = settled ? "You're all settled up" : (b > 0 ? 'You are owed overall' : 'You owe overall');
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TB.ink, width: 2),
        boxShadow: const [BoxShadow(color: Color(0xFFD8C9F2), offset: Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned(right: 24, top: 20, child: _Confetti(color: TB.sun, angle: 35)),
          const Positioned(right: 54, top: 45, child: _Confetti(color: Color(0xFF74E0BD), angle: -30)),
          const Positioned(right: 18, top: 73, child: _Confetti(color: Color(0xFFFF9ABF), angle: 70)),
          const Positioned(right: 82, top: 15, child: _Confetti(color: Color(0xFF8ED7FF), angle: 100)),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('YOUR BALANCE', style: TB.label(10.5, color: const Color(0xFFCED8FF))),
                const SizedBox(height: 7),
                Text(
                  settled ? TB.money(0) : TB.money(b, sign: true),
                  style: TB.h(32, color: Colors.white),
                ),
                Text(sub, style: TB.t(12, color: const Color(0xFFDCE3FF))),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _CardButton(
                        label: 'Settle up',
                        background: TB.butter,
                        foreground: const Color(0xFF4A3D18),
                        onTap: () => showSettleUpSheet(context, trip),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _CardButton(
                        label: 'View balances',
                        trailing: true,
                        background: const Color(0x1DFFFFFF),
                        foreground: Colors.white,
                        onTap: () => showBalancesSheet(context, trip),
                      ),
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
  final double angle;
  const _Confetti({required this.color, required this.angle});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle * math.pi / 180,
      child: Container(
        width: 11,
        height: 5,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
      ),
    );
  }
}

class _CardButton extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;
  final bool trailing;
  const _CardButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.trailing = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: SizedBox(
          height: 40,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TB.t(12.5, color: foreground, weight: FontWeight.w700),
                ),
              ),
              if (trailing) ...[const SizedBox(width: 4), TbIcon('arrow', size: 16, color: foreground)],
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Totals ─────────────────────────────

class _GroupTotals extends StatelessWidget {
  final MoneySummary summary;
  const _GroupTotals({required this.summary});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 22),
      child: TbCard(
        color: const Color(0xFFE3F6FF),
        radius: 15,
        padding: const EdgeInsets.all(14),
        child: IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const TbIconBox('wallet', tone: TbTone.blue, size: 38),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Group total', style: TB.t(11.5, color: TB.muted)),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(TB.money(summary.groupTotal), style: TB.t(16, weight: FontWeight.w800)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const VerticalDivider(color: TB.border, width: 20, thickness: 1),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your group share', style: TB.t(11.5, color: TB.muted)),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(TB.money(summary.myGroupShare), style: TB.t(16, weight: FontWeight.w800)),
                      ),
                      if (summary.iPaidForGroup > 0)
                        Text('You paid ${TB.money(summary.iPaidForGroup)}', style: TB.t(11, color: TB.green)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "My expenses" header: the money you brought, what's left, and how it adds up.
class _MyMoneyCard extends ConsumerWidget {
  final TripEntity trip;
  final MoneySummary summary;
  const _MyMoneyCard({required this.trip, required this.summary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brought = ref.watch(myTripMoneyProvider(trip.id));
    final spent = summary.myTotal;
    final balance = summary.balance;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TbCard(
        color: const Color(0xFFFFF0F6),
        radius: 17,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (brought == null) ...[
              Row(
                children: [
                  const TbIconBox('wallet', tone: TbTone.coral, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('How much money are you taking?', style: TB.t(14.5, weight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text(
                          'Add it once. Every expense then brings your "money left" down.',
                          style: TB.t(12, color: TB.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TbPrimaryButton(
                label: 'Set my trip money',
                icon: 'plus',
                onPressed: () => showTripMoneySheet(context, trip),
              ),
            ] else
              Builder(builder: (context) {
                final left = brought - spent;
                final over = left < -0.009;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                over ? 'OVER BUDGET BY' : 'MONEY LEFT',
                                style: TB.label(10, color: over ? TB.red : TB.muted, spacing: 1),
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(TB.money(left.abs()), style: TB.h(30, color: over ? TB.red : TB.navy)),
                              ),
                              Text('of ${TB.money(brought)} I brought', style: TB.t(12, color: TB.muted)),
                            ],
                          ),
                        ),
                        TbTextButton(
                          label: 'Change',
                          icon: const TbIcon('edit', size: 15, color: TB.blue),
                          onTap: () => showTripMoneySheet(context, trip),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TbProgress(
                      value: brought <= 0 ? 1 : spent / brought,
                      color: over ? TB.red : (spent / brought > 0.8 ? TB.coral : TB.green),
                      background: Colors.white,
                      height: 9,
                    ),
                  ],
                );
              }),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD6C9DF)),
              ),
              child: Row(
                children: [
                  Expanded(child: _EqPart('Only me', summary.personalTotal)),
                  Text('+', style: TB.t(14, color: const Color(0xFFA1A9B8), weight: FontWeight.w700)),
                  const SizedBox(width: 6),
                  Expanded(child: _EqPart('My share of group', summary.myGroupShare)),
                  Text('=', style: TB.t(14, color: const Color(0xFFA1A9B8), weight: FontWeight.w700)),
                  const SizedBox(width: 6),
                  Expanded(child: _EqPart('I spent', spent)),
                ],
              ),
            ),
            if (balance.abs() >= 0.01) ...[
              const SizedBox(height: 10),
              Text(
                balance > 0
                    ? 'Friends still owe you ${TB.money(balance)}. It is counted as yours above.'
                    : 'You still owe friends ${TB.money(-balance)}. It is already taken out above.',
                style: TB.t(11.5, color: balance > 0 ? TB.green : TB.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EqPart extends StatelessWidget {
  final String label;
  final double value;
  const _EqPart(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, maxLines: 2, style: TB.t(10, color: TB.muted, height: 1.25)),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(TB.money(value), style: TB.t(13, weight: FontWeight.w800)),
        ),
      ],
    );
  }
}

// ───────────────────────────── Friends & payments ─────────────────────────────

class _FriendStrip extends ConsumerWidget {
  final TripEntity trip;
  final MoneySummary summary;
  const _FriendStrip({required this.trip, required this.summary});

  static const _tints = [Color(0xFFFFF0E8), Color(0xFFDEF8EB), Color(0xFFEEE7FF), Color(0xFFFFF3C9), Color(0xFFDFF3FF)];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final myId = me?.id ?? '';
    // You first, then everyone else.
    final members = [
      ...trip.members.where((m) => m.userId == myId),
      ...trip.members.where((m) => m.userId != myId),
    ];
    return SizedBox(
      // Card: padding + avatar + two lines of text, which grow with the font size.
      height: 92 + MediaQuery.textScalerOf(context).scale(34),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(bottom: 18, top: 2),
        itemCount: members.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final m = members[i];
          final isMe = m.userId == myId;
          final upi = isMe ? me?.upiId : m.user?.upiId;
          final hasUpi = upi != null && Upi.isValid(upi);
          final owe = summary.debts
              .where((d) => d.fromUserId == myId && d.toUserId == m.userId)
              .fold<double>(0, (s, d) => s + d.amount);
          final String caption;
          final Color captionColor;
          if (isMe) {
            caption = hasUpi ? 'My QR' : 'Add my QR';
            captionColor = TB.blue;
          } else if (owe > 0) {
            caption = 'Pay ${TB.money(owe)}';
            captionColor = TB.red;
          } else {
            caption = hasUpi ? 'UPI QR' : 'No QR yet';
            captionColor = hasUpi ? TB.blue : TB.faint;
          }
          return Transform.rotate(
            angle: (i.isEven ? -1 : 1) * math.pi / 180,
            child: GestureDetector(
              onTap: () {
                if (isMe && !hasUpi) {
                  showUpiSetupSheet(context);
                  return;
                }
                showUpiPaySheet(
                  context,
                  payeeId: m.userId,
                  payeeName: isMe ? (me?.displayName ?? m.displayName) : m.displayName,
                  upiId: upi,
                  amount: owe > 0 ? owe : null,
                  isMe: isMe,
                  note: 'TripBuddy · ${trip.name}',
                  onMarkPaid: isMe
                      ? null
                      : (amount) => ref.read(expensesProvider(trip.id).notifier).settleDebt(
                            fromUserId: myId,
                            fromUserName: me?.displayName ?? 'You',
                            toUserId: m.userId,
                            toUserName: m.displayName,
                            amount: amount,
                          ),
                );
              },
              child: Container(
                width: 82,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                decoration: BoxDecoration(
                  color: _tints[i % _tints.length],
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x2B3A3654), width: 1.5),
                  boxShadow: const [BoxShadow(color: Color(0xFFDED5E7), offset: Offset(0, 3))],
                ),
                child: Column(
                  children: [
                    UserAvatar(name: m.displayName, seed: m.userId, size: 38, borderColor: Colors.white),
                    const SizedBox(height: 5),
                    Text(
                      isMe ? 'You' : m.displayName.split(' ').first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TB.t(12, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TB.t(10.5, color: captionColor, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────────── Rows ─────────────────────────────

class _ExpenseRow extends StatelessWidget {
  final String emoji;
  final String title;
  final String meta;
  final String amount;
  final String note;
  final Color noteColor;
  final bool alt;
  final VoidCallback onTap;

  const _ExpenseRow({
    required this.emoji,
    required this.title,
    required this.meta,
    required this.amount,
    required this.note,
    required this.noteColor,
    required this.alt,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: TB.border))),
        child: Row(
          children: [
            Transform.rotate(
              angle: (alt ? 3 : -3) * math.pi / 180,
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: alt ? const Color(0xFFE5F7EF) : const Color(0xFFFFF3C9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: alt ? const Color(0xFF9AD8BF) : const Color(0xFFE2C96E), width: 1.5),
                  boxShadow: const [BoxShadow(color: TB.ink, offset: Offset(2, 2))],
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 20)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TB.t(13.5, weight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: TB.t(11.5, color: TB.muted)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(amount, style: TB.t(13.5, weight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(note, style: TB.t(11.5, color: noteColor, weight: FontWeight.w600)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final String emoji;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;
  const _Message({required this.emoji, required this.title, required this.body, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 26),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 38)),
          const SizedBox(height: 8),
          Text(title, textAlign: TextAlign.center, style: TB.h(18)),
          const SizedBox(height: 4),
          Text(body, textAlign: TextAlign.center, style: TB.t(13, color: TB.muted)),
          if (action != null) ...[
            const SizedBox(height: 14),
            SizedBox(width: 230, child: TbPrimaryButton(label: action!, onPressed: onAction)),
          ],
        ],
      ),
    );
  }
}
