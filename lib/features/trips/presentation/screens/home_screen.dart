import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/design/tb.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/illustrations.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../activity/activity_feed.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../expenses/presentation/providers/expense_provider.dart';
import '../../../guide/guide_screen.dart';
import '../../../packing/presentation/providers/packing_provider.dart';
import '../../../shell/shell_providers.dart';
import '../../domain/trip_entity.dart';
import '../providers/trip_provider.dart';
import '../trip_navigation.dart';
import '../widgets/trip_sheets.dart';
import '../widgets/trip_visuals.dart';

/// "Home" tab: greeting, your next trip, quick numbers, latest activity and
/// all your trips.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 5) return 'Up late';
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tripsAsync = ref.watch(tripsProvider);
    final user = ref.watch(currentUserProvider);
    final trips = tripsAsync.valueOrNull ?? const <TripEntity>[];
    final current = ref.watch(currentTripProvider);

    void goTab(ShellTab tab) => ref.read(shellTabProvider.notifier).state = tab;

    final sorted = [
      ...trips.where((t) => t.isOngoing),
      ...trips.where((t) => t.isUpcoming),
      ...trips.where((t) => t.isPast).toList().reversed,
    ];

    return TbDotted(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => pullRefresh(context, () => ref.read(tripsProvider.notifier).refresh(throwOnError: true)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
            children: [
              TbPageHeader(
                eyebrow: DateFormat('EEEE, MMM d').format(DateTime.now()),
                title: '${_greeting()}, ${user?.firstName ?? 'traveler'}',
                action: Semantics(
                  button: true,
                  label: 'Profile',
                  child: GestureDetector(
                    onTap: () => goTab(ShellTab.profile),
                    child: UserAvatar(
                      name: user?.displayName ?? '?',
                      seed: user?.id,
                      size: 46,
                      borderColor: Colors.white,
                    ),
                  ),
                ),
              ),
              const GuideCard(),
              if (tripsAsync.isLoading && !tripsAsync.hasValue)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (tripsAsync.hasError && !tripsAsync.hasValue)
                _ErrorBox(
                  message: friendlyError(tripsAsync.error!),
                  onRetry: () => ref.read(tripsProvider.notifier).refresh(),
                )
              else if (trips.isEmpty || current == null)
                const _Welcome()
              else ...[
                _BuddyBanner(trip: current).animate().fadeIn(duration: 300.ms),
                const SizedBox(height: 16),
                _HeroCard(trip: current, onTap: () => goTab(ShellTab.trips))
                    .animate()
                    .fadeIn(duration: 350.ms)
                    .slideY(begin: 0.05, end: 0),
                const SizedBox(height: 26),
                TbSectionTitle(
                  eyebrow: 'Quick glance',
                  title: 'Trip at a glance',
                  sparkle: true,
                  actionLabel: 'View trip',
                  onAction: () => goTab(ShellTab.trips),
                ),
                _Glance(trip: current),
                const SizedBox(height: 26),
                _LatestActivity(trip: current),
                const SizedBox(height: 10),
                TbSectionTitle(eyebrow: 'Your trips · ${trips.length}', title: 'All trips'),
                for (final t in sorted) ...[
                  _TripRow(trip: t, selected: t.id == current.id),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TbPrimaryButton(label: 'New trip', icon: 'plus', onPressed: () => showTripFormSheet(context)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TbOutlineButton(
                        label: 'Join trip',
                        icon: 'scan',
                        foreground: TB.blue,
                        onPressed: () => showJoinTripSheet(context),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Banner + hero ─────────────────────────────

class _BuddyBanner extends StatelessWidget {
  final TripEntity trip;
  const _BuddyBanner({required this.trip});

  @override
  Widget build(BuildContext context) {
    final place = trip.destination.split(',').first.trim();
    final String headline;
    final String sub;
    if (trip.isOngoing) {
      headline = 'Day ${trip.currentDayNumber} in $place!';
      final left = trip.durationDays - trip.currentDayNumber;
      sub = left <= 0 ? 'Last day. Make it count!' : '${AppFormatters.plural(left, 'more day')} of fun to go.';
    } else if (trip.isUpcoming) {
      headline = 'Ready, set, $place!';
      final d = trip.daysUntilStart;
      sub = d <= 1 ? 'The fun begins tomorrow. Pack up!' : 'Only $d days until the fun begins.';
    } else {
      headline = 'What a trip to $place!';
      sub = 'Settle up and relive the memories.';
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 108),
          padding: const EdgeInsets.fromLTRB(17, 16, 112, 16),
          decoration: BoxDecoration(
            color: const Color(0xFFDFF7ED),
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: TB.ink, width: 2),
            boxShadow: const [BoxShadow(color: TB.ink, offset: Offset(5, 6))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('YOUR TRAVEL BUDDY SAYS', style: TB.label(10, color: const Color(0xFF4F876F), spacing: 1.2)),
              const SizedBox(height: 5),
              Text(headline, maxLines: 2, overflow: TextOverflow.ellipsis, style: TB.h(21).copyWith(height: 1.1)),
              const SizedBox(height: 5),
              Text(sub, style: TB.t(11.5, color: TB.muted)),
            ],
          ),
        ),
        const Positioned(
          right: 12,
          top: 6,
          child: Text('✦', style: TextStyle(color: Color(0xFFFF6F61), fontSize: 23)),
        ),
        const Positioned(right: 18, bottom: -7, child: SuitcaseBuddy(size: 92)),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  final TripEntity trip;
  final VoidCallback onTap;
  const _HeroCard({required this.trip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(24);
    return Container(
      decoration: BoxDecoration(
        borderRadius: r,
        border: Border.all(color: TB.cardBorder, width: 1.5),
        boxShadow: const [BoxShadow(color: TB.cardShadow, offset: Offset(0, 5))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22.5),
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  // Grows with the system text size so the title never gets cut off.
                  height: MediaQuery.textScalerOf(context).scale(220).clamp(220, 300).toDouble(),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      DecoratedBox(decoration: BoxDecoration(gradient: AppColors.tripGradient(trip.id))),
                      const TravelDoodles(),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x103D2D80), Color(0xA630204D)],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: TbPill(
                                    tripStatusLabel(trip),
                                    background: TB.butter,
                                    foreground: const Color(0xFF493E22),
                                    upper: false,
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: const BoxDecoration(color: TB.coral, shape: BoxShape.circle),
                                  child: const Center(child: TbIcon('arrow', size: 20, color: Colors.white)),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Text(
                              trip.isOngoing ? 'Happening now' : (trip.isPast ? 'Your last adventure' : 'Your next adventure'),
                              style: TB.t(13, color: Colors.white.withValues(alpha: 0.85)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              trip.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TB.h(30, color: Colors.white).copyWith(height: 1.1),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const TbIcon('calendar', size: 16, color: Colors.white),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    '${AppFormatters.dateRange(trip.startDate, trip.endDate)}  ·  '
                                    '${AppFormatters.plural(trip.durationDays, 'day')}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TB.t(12.5, color: Colors.white, weight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  constraints: const BoxConstraints(minHeight: 64),
                  color: const Color(0xFFFFFDFB),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      AvatarStack(
                        people: [for (final m in trip.members) AvatarInfo(id: m.userId, name: m.displayName)],
                        size: 30,
                        maxVisible: 3,
                        ringColor: Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          AppFormatters.plural(trip.members.length, 'traveler'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TB.t(12.5, weight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(color: Color(0xFF49C9A5), shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                trip.destination,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TB.t(12, color: TB.muted, weight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Trip at a glance ─────────────────────────────

class _Glance extends ConsumerWidget {
  final TripEntity trip;
  const _Glance({required this.trip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(expensesProvider(trip.id));
    final summary = ref.watch(moneySummaryProvider(trip.id));
    final packing = ref.watch(packingProvider(trip.id)).valueOrNull;
    final loaded = expensesAsync.hasValue;
    final packed = (packing ?? const []).where((i) => i.isPacked).length;
    final items = packing?.length ?? 0;

    void goExpenses() => ref.read(shellTabProvider.notifier).state = ShellTab.expenses;

    final brought = ref.watch(myTripMoneyProvider(trip.id));
    final String budgetValue;
    final String budgetSub;
    final String budgetLabel;
    if (brought != null) {
      final left = brought - summary.myTotal;
      budgetLabel = left >= 0 ? 'My money left' : 'Over my budget';
      budgetValue = loaded ? TB.money(left.abs()) : '…';
      budgetSub = 'of ${TB.money(brought)}';
    } else {
      final b = summary.balance;
      budgetLabel = 'Your balance';
      budgetValue = !loaded ? '…' : (b.abs() < 0.01 ? TB.money(0) : TB.money(b, sign: true));
      budgetSub = b.abs() < 0.01 ? 'all settled up' : (b > 0 ? 'friends owe you' : 'you owe');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TbCard(
          onTap: goExpenses,
          radius: 18,
          color: const Color(0xFFEFEAFF),
          padding: const EdgeInsets.fromLTRB(15, 15, 10, 15),
          child: Row(
            children: [
              const TbIconBox('wallet', tone: TbTone.yellow, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total trip expenses', style: TB.t(12.5, color: TB.muted)),
                    const SizedBox(height: 2),
                    Text(loaded ? TB.money(summary.groupTotal) : '…', style: TB.t(21, weight: FontWeight.w800)),
                    Text(
                      '${AppFormatters.plural(summary.groupCount, 'group expense')} · you spent ${TB.money(summary.myTotal)}',
                      maxLines: 2,
                      style: TB.t(11.5, color: const Color(0xFF9AA2B2)),
                    ),
                  ],
                ),
              ),
              const TbIcon('arrow', size: 20, color: TB.faint),
            ],
          ),
        ),
        const SizedBox(height: 11),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _StatTile(
                  color: TB.mintTile,
                  icon: 'wallet',
                  tone: TbTone.green,
                  label: budgetLabel,
                  value: budgetValue,
                  sub: budgetSub,
                  onTap: goExpenses,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: _StatTile(
                  color: TB.peachTile,
                  icon: 'check',
                  tone: TbTone.coral,
                  label: 'Ready to pack',
                  value: packing == null ? '…' : (items == 0 ? '0%' : '${(packed * 100 / items).round()}%'),
                  sub: items == 0 ? 'no list yet' : '$packed of $items items',
                  onTap: () => openTripSection(context, ref, trip, TripSection.packing),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final Color color;
  final String icon;
  final TbTone tone;
  final String label;
  final String value;
  final String sub;
  final VoidCallback onTap;

  const _StatTile({
    required this.color,
    required this.icon,
    required this.tone,
    required this.label,
    required this.value,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TbCard(
      onTap: onTap,
      radius: 18,
      color: color,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TbIconBox(icon, tone: tone, size: 36),
          const SizedBox(height: 12),
          Text(label, style: TB.t(12.5, color: TB.muted)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: TB.t(21, weight: FontWeight.w800)),
          ),
          Text(sub, style: TB.t(11.5, color: const Color(0xFF9AA2B2))),
        ],
      ),
    );
  }
}

// ───────────────────────────── Activity preview ─────────────────────────────

class _LatestActivity extends ConsumerWidget {
  final TripEntity trip;
  const _LatestActivity({required this.trip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(activityFeedProvider(trip.id)).take(2).toList();
    final me = ref.watch(currentUserIdProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TbSectionTitle(
          title: 'Latest activity',
          actionLabel: 'See all',
          onAction: () => ref.read(shellTabProvider.notifier).state = ShellTab.activity,
        ),
        if (feed.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              'Nothing yet. Add a plan or an expense and your friends will see it here.',
              style: TB.t(13, color: TB.muted),
            ),
          ),
        for (final item in feed)
          Container(
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFFE4DCEC)),
              boxShadow: const [BoxShadow(color: Color(0xFFE8E0EF), offset: Offset(0, 3))],
            ),
            child: Row(
              children: [
                UserAvatar(name: item.actorName, seed: item.actorId, size: 36),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(
                            text: item.actorId == me ? 'You' : item.actorName.split(' ').first,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          TextSpan(text: ' ${item.before}'),
                          if (item.highlight != null) TextSpan(text: ' ${item.highlight}'),
                          if (item.after.isNotEmpty) TextSpan(text: ' ${item.after}'),
                        ]),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TB.t(13, height: 1.4),
                      ),
                      const SizedBox(height: 3),
                      Text(timeAgo(item.at), style: TB.t(11, color: TB.faint)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: item.kind == ActivityKind.expense || item.kind == ActivityKind.payback
                        ? const Color(0xFFE0F7D5)
                        : const Color(0xFFDFF2FF),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Center(
                    child: TbIcon(
                      item.icon,
                      size: 18,
                      color: item.kind == ActivityKind.expense || item.kind == ActivityKind.payback
                          ? const Color(0xFF478A31)
                          : const Color(0xFF3182B8),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ───────────────────────────── Trips list ─────────────────────────────

class _TripRow extends ConsumerWidget {
  final TripEntity trip;
  final bool selected;
  const _TripRow({required this.trip, required this.selected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TbCard(
      onTap: () => openTripTab(ref, trip.id),
      radius: 16,
      padding: const EdgeInsets.all(12),
      borderColor: selected ? TB.blue.withValues(alpha: 0.55) : null,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: AppColors.tripGradient(trip.id),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(tripIcon(trip), color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trip.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TB.t(14.5, weight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(
                  '${trip.destination} · ${AppFormatters.dateRange(trip.startDate, trip.endDate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TB.t(12, color: TB.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trip.isOngoing
              ? const TbPill.green('Live')
              : (trip.isUpcoming ? TbPill.amber(tripStatusLabel(trip), upper: false) : const TbPill.neutral('Done')),
        ],
      ),
    );
  }
}

// ───────────────────────────── Empty / error ─────────────────────────────

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
          decoration: BoxDecoration(
            color: const Color(0xFFDFF7ED),
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: TB.ink, width: 2),
            boxShadow: const [BoxShadow(color: TB.ink, offset: Offset(5, 6))],
          ),
          child: Column(
            children: [
              const SuitcaseBuddy(size: 120)
                  .animate()
                  .scale(begin: const Offset(0.8, 0.8), duration: 450.ms, curve: Curves.easeOutBack),
              const SizedBox(height: 14),
              Text('Let’s plan a trip!', textAlign: TextAlign.center, style: TB.h(24)),
              const SizedBox(height: 6),
              Text(
                'Create a trip and invite your friends with a QR code, or scan a friend’s code to join theirs.',
                textAlign: TextAlign.center,
                style: TB.t(13.5, color: TB.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        TbPrimaryButton(label: 'Create a trip', icon: 'plus', onPressed: () => showTripFormSheet(context)),
        const SizedBox(height: 12),
        TbOutlineButton(
          label: 'Join with a code or QR',
          icon: 'scan',
          foreground: TB.blue,
          onPressed: () => showJoinTripSheet(context),
        ),
        const SizedBox(height: 26),
        Text('HOW IT WORKS', style: TB.label(11)),
        const SizedBox(height: 10),
        const _Step(n: 1, title: 'Make a trip', body: 'Just a name, the place and the dates.'),
        const _Step(n: 2, title: 'Invite friends', body: 'They scan your trip QR or type the 6-letter code.'),
        const _Step(n: 3, title: 'Plan and split', body: 'Plans, packing, polls and chat. Bills split fairly, paid back by UPI.'),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  final int n;
  final String title;
  final String body;
  const _Step({required this.n, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: TB.sun, shape: BoxShape.circle, border: Border.all(color: TB.ink, width: 1.5)),
            child: Text('$n', style: TB.t(13, weight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TB.t(14, weight: FontWeight.w800)),
                Text(body, style: TB.t(12.5, color: TB.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorBox({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 50),
      child: Column(
        children: [
          const Text('📡', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 10),
          Text("Couldn't load your trips", style: TB.h(19)),
          const SizedBox(height: 4),
          Text(message, textAlign: TextAlign.center, style: TB.t(13, color: TB.muted)),
          const SizedBox(height: 16),
          SizedBox(width: 180, child: TbPrimaryButton(label: 'Try again', onPressed: onRetry)),
        ],
      ),
    );
  }
}
