import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/design/tb.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/illustrations.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../expenses/presentation/providers/expense_provider.dart';
import '../../../expenses/presentation/widgets/expense_sheets.dart';
import '../../../itinerary/domain/itinerary_item_entity.dart';
import '../../../itinerary/presentation/providers/itinerary_provider.dart';
import '../../../itinerary/presentation/widgets/activity_sheet.dart';
import '../../../shell/shell_providers.dart';
import '../../domain/trip_entity.dart';
import '../providers/trip_provider.dart';
import '../trip_navigation.dart';
import '../widgets/trip_sheets.dart';
import '../widgets/trip_visuals.dart';

/// "Trips" tab: the current trip's overview (cover, money, tools, today).
class TripTab extends ConsumerWidget {
  const TripTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(currentTripProvider);
    final loading = ref.watch(tripsProvider.select((s) => s.isLoading && !s.hasValue));
    if (trip == null) {
      return TbDotted(
        child: loading ? const Center(child: CircularProgressIndicator()) : const _NoTrip(),
      );
    }
    return _TripOverview(trip: trip);
  }
}

class _NoTrip extends StatelessWidget {
  const _NoTrip();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SuitcaseBuddy(size: 120),
              const SizedBox(height: 16),
              Text('No trip yet', style: TB.h(24)),
              const SizedBox(height: 6),
              Text(
                'Create a trip or join your friends with their code or QR.',
                textAlign: TextAlign.center,
                style: TB.t(14, color: TB.muted),
              ),
              const SizedBox(height: 22),
              TbPrimaryButton(label: 'Create a trip', icon: 'plus', onPressed: () => showTripFormSheet(context)),
              const SizedBox(height: 10),
              TbOutlineButton(label: 'Join with code or QR', icon: 'scan', onPressed: () => showJoinTripSheet(context)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TripOverview extends ConsumerWidget {
  final TripEntity trip;
  const _TripOverview({required this.trip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open(TripSection s) => openTripSection(context, ref, trip, s);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: TbDotted(
        child: RefreshIndicator(
          onRefresh: () => pullRefresh(context, () async {
            await ref.read(tripsProvider.notifier).refresh(throwOnError: true);
            await ref.read(itineraryProvider(trip.id).notifier).refresh(throwOnError: true);
            await ref.read(expensesProvider(trip.id).notifier).refresh(throwOnError: true);
          }),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 110),
            children: [
              _Cover(trip: trip),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 68,
                      child: Row(
                        children: [
                          AvatarStack(
                            people: [for (final m in trip.members) AvatarInfo(id: m.userId, name: m.displayName)],
                            size: 38,
                            ringColor: Colors.white,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => open(TripSection.members),
                                icon: const TbIcon('users', size: 18, color: TB.blue),
                                label: Text(
                                  AppFormatters.plural(trip.members.length, 'member'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TB.t(13, color: TB.blue, weight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if ((trip.description ?? '').trim().isNotEmpty) ...[
                      TbCard(
                        color: const Color(0xFFFFF5CA),
                        padding: const EdgeInsets.all(14),
                        child: Text(trip.description!.trim(), style: TB.t(13.5)),
                      ),
                      const SizedBox(height: 16),
                    ],
                    _MoneyCard(trip: trip, onTap: () => open(TripSection.expenses)),
                    const SizedBox(height: 24),
                    Text('Plan together', style: TB.h(19)),
                    const SizedBox(height: 12),
                    _ToolGrid(onOpen: open),
                    _TodayPlans(trip: trip, onOpenAll: () => open(TripSection.itinerary)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Cover ─────────────────────────────

class _Cover extends ConsumerWidget {
  final TripEntity trip;
  const _Cover({required this.trip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = MediaQuery.paddingOf(context).top;
    final pill = trip.isOngoing
        ? 'Live · day ${trip.currentDayNumber} of ${trip.durationDays}'
        : tripStatusTag(trip);
    return Container(
      height: 236 + top,
      decoration: const BoxDecoration(
        color: Color(0xFFBDEBFF),
        border: Border(bottom: BorderSide(color: TB.ink, width: 3)),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: CoastIllustration()),
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, top + 14, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _StickerRound(
                        icon: 'back',
                        tooltip: 'Back to home',
                        onTap: () => ref.read(shellTabProvider.notifier).state = ShellTab.home,
                      ),
                      const Spacer(),
                      _StickerRound(
                        icon: 'qr',
                        tooltip: 'Invite friends',
                        onTap: () => showInviteSheet(context, trip),
                      ),
                      const SizedBox(width: 10),
                      TripMenuButton(trip: trip, child: const _StickerRound(icon: 'more', tooltip: null, onTap: null)),
                    ],
                  ),
                  const Spacer(),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                      decoration: BoxDecoration(
                        color: const Color(0xE8FFFAF0),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: TB.ink, width: 2),
                        boxShadow: const [BoxShadow(color: TB.ink, offset: Offset(4, 4))],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TbPill.sun(pill),
                          const SizedBox(height: 7),
                          Text(trip.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TB.h(24)),
                          const SizedBox(height: 3),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const TbIcon('pin', size: 15, color: Color(0xFF554F64)),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '${trip.destination} · ${AppFormatters.dateRange(trip.startDate, trip.endDate)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TB.t(13, color: const Color(0xFF554F64)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StickerRound extends StatelessWidget {
  final String icon;
  final String? tooltip;
  final VoidCallback? onTap;
  const _StickerRound({required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final circle = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFAF0),
        shape: BoxShape.circle,
        border: Border.all(color: TB.ink, width: 2),
        boxShadow: const [BoxShadow(color: TB.ink, offset: Offset(2, 2))],
      ),
      child: Center(child: TbIcon(icon, size: 19, color: TB.ink)),
    );
    if (onTap == null) return circle;
    return Tooltip(
      message: tooltip ?? '',
      child: GestureDetector(onTap: onTap, child: circle),
    );
  }
}

// ───────────────────────────── Money ─────────────────────────────

/// Group spend so far, plus how much of your own trip money is left.
class _MoneyCard extends ConsumerWidget {
  final TripEntity trip;
  final VoidCallback onTap;
  const _MoneyCard({required this.trip, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneySummaryProvider(trip.id));
    final brought = ref.watch(myTripMoneyProvider(trip.id));
    final left = brought == null ? null : brought - money.myTotal;
    const sub = Color(0xFFDCD5FF);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0xFFD8C9F2), offset: Offset(0, 6))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('GROUP SPEND', style: TB.label(10.5, color: sub)),
                      const SizedBox(height: 5),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: TB.money(money.groupTotal), style: TB.h(23, color: Colors.white)),
                            TextSpan(text: '  spent', style: TB.t(12.5, color: sub)),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (left != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        left >= 0 ? '${TB.money(left)} left' : '${TB.money(-left)} over',
                        style: TB.t(14, color: Colors.white, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text('of my ${TB.money(brought!)}', style: TB.t(11, color: sub)),
                    ],
                  )
                else
                  GestureDetector(
                    onTap: () => showTripMoneySheet(context, trip),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0x26FFFFFF),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text('Set my money', style: TB.t(12, color: Colors.white, weight: FontWeight.w700)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TbProgress(value: _tripProgress(trip), color: TB.sun, background: const Color(0x26FFFFFF)),
            const SizedBox(height: 7),
            Text(_progressLabel(trip), style: TB.t(11, color: sub)),
          ],
        ),
      ),
    );
  }

  static double _tripProgress(TripEntity t) {
    if (t.isPast) return 1;
    if (t.isUpcoming) return 0;
    return t.currentDayNumber / math.max(1, t.durationDays);
  }

  static String _progressLabel(TripEntity t) {
    if (t.isOngoing) return 'Day ${t.currentDayNumber} of ${t.durationDays}';
    if (t.isUpcoming) return t.daysUntilStart == 1 ? 'Starts tomorrow' : 'Starts in ${t.daysUntilStart} days';
    return 'Trip completed';
  }
}

// ───────────────────────────── Tools ─────────────────────────────

class _ToolGrid extends StatelessWidget {
  final void Function(TripSection) onOpen;
  const _ToolGrid({required this.onOpen});

  static const _tools = [
    (TripSection.itinerary, 'Itinerary', 'calendar', TbTone.blue, Color(0xFFE8F3FF)),
    (TripSection.packing, 'Packing', 'bag', TbTone.green, Color(0xFFDEF8EB)),
    (TripSection.polls, 'Polls', 'vote', TbTone.amber, Color(0xFFFFF0C7)),
    (TripSection.chat, 'Group chat', 'message', TbTone.violet, Color(0xFFF6E4FF)),
    (TripSection.invite, 'Invite by QR', 'qr', TbTone.sky, Color(0xFFE3F6FF)),
  ];

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < _tools.length; i += 2) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(child: _ToolTile(tool: _tools[i], onOpen: onOpen)),
            // An odd last tile (Invite) gets the whole row.
            if (i + 1 < _tools.length) ...[
              const SizedBox(width: 10),
              Expanded(child: _ToolTile(tool: _tools[i + 1], onOpen: onOpen)),
            ],
          ],
        ),
      ));
    }
    return Column(children: rows);
  }
}

class _ToolTile extends StatelessWidget {
  final (TripSection, String, String, TbTone, Color) tool;
  final void Function(TripSection) onOpen;
  const _ToolTile({required this.tool, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final (section, label, icon, tone, bg) = tool;
    final (_, fg) = TbIconBox.colors(tone);
    return Container(
      height: 66,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x263A3654), width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0xFFE3DBE9), offset: Offset(0, 3))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => onOpen(section),
          child: Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [
              Positioned(
                right: -8,
                top: -8,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: fg.withValues(alpha: 0.25), width: 2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    TbIconBox(icon, tone: tone, size: 36),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TB.t(13, weight: FontWeight.w700)),
                    ),
                    const TbIcon('arrow', size: 18, color: TB.navy),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Today ─────────────────────────────

class _TodayPlans extends ConsumerWidget {
  final TripEntity trip;
  final VoidCallback onOpenAll;
  const _TodayPlans({required this.trip, required this.onOpenAll});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (trip.isPast) return const SizedBox.shrink();
    final today = AppFormatters.dateOnly(DateTime.now());
    final day = trip.isOngoing ? today : AppFormatters.dateOnly(trip.startDate);
    final items = (ref.watch(itineraryProvider(trip.id)).valueOrNull ?? const <ItineraryItemEntity>[])
        .where((i) => AppFormatters.dateOnly(i.date) == day)
        .toList();
    final label = DateFormat('MMMM d').format(day).toUpperCase();

    return Padding(
      padding: const EdgeInsets.only(top: 17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TbSectionTitle(
            eyebrow: trip.isOngoing ? 'Today · $label' : 'Day 1 · $label',
            title: trip.isOngoing ? 'On the itinerary' : 'First day plans',
            actionLabel: 'Full schedule',
            onAction: onOpenAll,
          ),
          if (items.isEmpty)
            TbCard(
              radius: 14,
              padding: const EdgeInsets.all(14),
              onTap: () => showActivitySheet(context, trip: trip, initialDate: day),
              child: Row(
                children: [
                  const TbIconBox('plus', tone: TbTone.blue, size: 34),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text('Nothing planned yet — add the first plan', style: TB.t(13, color: TB.muted)),
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < items.length && i < 4; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Transform.rotate(
                  angle: (i.isEven ? -0.35 : 0.35) * math.pi / 180,
                  child: _MiniPlan(item: items[i], amber: i.isOdd, onTap: onOpenAll),
                ),
              ),
        ],
      ),
    );
  }
}

class _MiniPlan extends StatelessWidget {
  final ItineraryItemEntity item;
  final bool amber;
  final VoidCallback onTap;
  const _MiniPlan({required this.item, required this.amber, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final start = item.startTime;
    final location = (item.location ?? '').trim();
    return TbCard(
      radius: 14,
      padding: const EdgeInsets.all(13),
      onTap: onTap,
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                start != null ? DateFormat('H:mm').format(start) : 'Any',
                maxLines: 1,
                style: TB.t(12, weight: FontWeight.w700),
              ),
            ),
          ),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: amber ? const Color(0xFFE39635) : TB.blue, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TB.t(13, weight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(
                  [if (location.isNotEmpty) location, _categoryLabel(item.category)].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TB.t(11.5, color: TB.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _categoryLabel(String c) => switch (c) {
      'transport' => 'Travel',
      'stay' => 'Stay',
      'activity' => 'Activity',
      'food' => 'Food',
      _ => 'Plan',
    };
