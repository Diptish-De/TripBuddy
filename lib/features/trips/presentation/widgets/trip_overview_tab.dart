import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/illustrations.dart';
import '../../../../core/widgets/playful.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../expenses/presentation/providers/expense_provider.dart';
import '../../../itinerary/domain/itinerary_item_entity.dart';
import '../../../itinerary/presentation/providers/itinerary_provider.dart';
import '../../../itinerary/presentation/widgets/activity_sheet.dart';
import '../../domain/trip_entity.dart';
import 'members_sheet.dart';
import 'trip_visuals.dart';

/// Where a "Plan together" tile leads.
enum TripSection { itinerary, expenses, packing, polls, notes, chat }

/// The trip's home tab, as in the Figma design: illustrated cover, crew,
/// spend card, "Plan together" tiles and what's on the plan today.
class TripOverviewTab extends ConsumerWidget {
  final TripEntity trip;
  final ValueChanged<TripSection> onOpen;
  final VoidCallback onInvite;
  final Widget menuButton;

  const TripOverviewTab({
    super.key,
    required this.trip,
    required this.onOpen,
    required this.onInvite,
    required this.menuButton,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final description = trip.description?.trim() ?? '';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Cover(trip: trip, onInvite: onInvite, menuButton: menuButton),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 66,
                  child: Row(
                    children: [
                      AvatarStack(
                        people: [for (final m in trip.members) AvatarInfo(id: m.userId, name: m.displayName)],
                        size: 32,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => showMembersSheet(context, trip),
                            icon: const Icon(Icons.group_outlined, size: 18),
                            label: Text(
                              AppFormatters.plural(trip.members.length, 'member'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (description.isNotEmpty) ...[
                  PlayCard(
                    color: p.tile(AppColors.tileButter),
                    shadowDepth: 3,
                    padding: const EdgeInsets.all(14),
                    child: Text(description, style: AppTypography.bodySmall.copyWith(color: p.textPrimary)),
                  ),
                  const SizedBox(height: 16),
                ],
                _SpendCard(trip: trip, onTap: () => onOpen(TripSection.expenses)),
                const SizedBox(height: 26),
                Text(
                  'Plan together',
                  style: AppTypography.headlineSmall.copyWith(color: p.textPrimary, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                _ToolGrid(onOpen: onOpen),
                if (!trip.isPast) ...[
                  const SizedBox(height: 28),
                  _TodayPlans(trip: trip, onOpenPlan: () => onOpen(TripSection.itinerary)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  final TripEntity trip;
  final VoidCallback onInvite;
  final Widget menuButton;

  const _Cover({required this.trip, required this.onInvite, required this.menuButton});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final top = MediaQuery.paddingOf(context).top;

    return Container(
      height: 236 + top,
      decoration: const BoxDecoration(
        color: AppColors.sky,
        border: Border(bottom: BorderSide(color: AppColors.ink, width: 3)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const CoastIllustration(),
          Padding(
            padding: EdgeInsets.fromLTRB(16, top + 10, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _RoundButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Back',
                      onTap: () => context.canPop() ? context.pop() : context.go('/'),
                    ),
                    const Spacer(),
                    _RoundButton(icon: Icons.person_add_alt_1_rounded, tooltip: 'Invite friends', onTap: onInvite),
                    const SizedBox(width: 10),
                    _RoundButton.custom(child: menuButton),
                  ],
                ),
                const Spacer(),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                    decoration: BoxDecoration(
                      color: const Color(0xF2FFFAF0),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.ink, width: 2),
                      boxShadow: const [BoxShadow(color: AppColors.ink, offset: Offset(4, 4))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TagPill(
                          text: trip.isOngoing ? 'Live · day ${trip.currentDayNumber} of ${trip.durationDays}' : tripStatusTag(trip),
                          background: trip.isOngoing ? AppColors.mint : AppColors.sun,
                          foreground: trip.isOngoing ? const Color(0xFF0E3B2E) : const Color(0xFF493B18),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          trip.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.headlineLarge.copyWith(color: AppColors.navy, fontSize: 23, height: 1.1),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.place_outlined, size: 15, color: Color(0xFF554F64)),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                '${trip.destination} · ${AppFormatters.dateRange(trip.startDate, trip.endDate)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption.copyWith(color: const Color(0xFF554F64)),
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
          if (p.isDark) const IgnorePointer(child: ColoredBox(color: Color(0x14000000))),
        ],
      ),
    );
  }
}

/// Cream round button with an ink outline (cover actions).
class _RoundButton extends StatelessWidget {
  final IconData? icon;
  final String? tooltip;
  final VoidCallback? onTap;
  final Widget? child;

  const _RoundButton({required this.icon, required this.tooltip, required this.onTap}) : child = null;
  const _RoundButton.custom({required this.child})
      : icon = null,
        tooltip = null,
        onTap = null;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: AppColors.ink, offset: Offset(2, 2))],
      ),
      child: Material(
        color: const Color(0xFFFFFAF0),
        shape: const CircleBorder(side: BorderSide(color: AppColors.ink, width: 2)),
        clipBehavior: Clip.antiAlias,
        child: IconTheme.merge(
          data: const IconThemeData(color: AppColors.ink, size: 20),
          child: child ??
              IconButton(
                tooltip: tooltip,
                padding: EdgeInsets.zero,
                icon: Icon(icon),
                onPressed: onTap,
              ),
        ),
      ),
    );
  }
}

class _SpendCard extends ConsumerWidget {
  final TripEntity trip;
  final VoidCallback onTap;
  const _SpendCard({required this.trip, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUserIdProvider);
    final expenses = ref.watch(expensesProvider(trip.id)).valueOrNull;
    final spending = (expenses ?? const []).where((e) => !e.isSettlement);
    final total = spending.fold<double>(0, (s, e) => s + e.amount);
    final net = (expenses ?? const []).fold<double>(0, (s, e) => s + e.netFor(uid));

    final String balance;
    final String balanceSub;
    if (net > 0.009) {
      balance = '${AppFormatters.currency(net)} to get';
      balanceSub = "you're owed";
    } else if (net < -0.009) {
      balance = '${AppFormatters.currency(-net)} to pay';
      balanceSub = 'you owe';
    } else {
      balance = 'All square';
      balanceSub = 'nobody owes you';
    }

    final double progress;
    final String progressLabel;
    if (trip.isOngoing) {
      progress = trip.currentDayNumber / trip.durationDays;
      progressLabel = 'Day ${trip.currentDayNumber} of ${trip.durationDays}';
    } else if (trip.isUpcoming) {
      progress = 0;
      final d = trip.daysUntilStart;
      progressLabel = d == 1 ? 'Starts tomorrow' : 'Starts in $d days';
    } else {
      progress = 1;
      progressLabel = 'Trip completed';
    }

    return PlayCard(
      onTap: onTap,
      sticker: true,
      gradient: AppColors.primaryGradient,
      radius: 18,
      padding: const EdgeInsets.all(17),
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
                    const Eyebrow('Trip spend', color: Color(0xFFDCD5FF)),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        expenses == null ? '…' : AppFormatters.currency(total),
                        style: AppTypography.amountMedium.copyWith(color: Colors.white, fontSize: 22),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      expenses == null ? '…' : balance,
                      textAlign: TextAlign.right,
                      style: AppTypography.labelSmall.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      balanceSub,
                      textAlign: TextAlign.right,
                      style: AppTypography.caption.copyWith(color: const Color(0xFFDCD5FF), fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: LinearProgressIndicator(
              value: progress.clamp(0, 1).toDouble(),
              minHeight: 6,
              color: AppColors.sun,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
            ),
          ),
          const SizedBox(height: 6),
          Text(progressLabel, style: AppTypography.caption.copyWith(color: const Color(0xFFDCD5FF), fontSize: 10.5)),
        ],
      ),
    );
  }
}

class _ToolGrid extends StatelessWidget {
  final ValueChanged<TripSection> onOpen;
  const _ToolGrid({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    const tools = [
      (TripSection.itinerary, 'Itinerary', Icons.calendar_month_rounded, AppColors.tileSky, Color(0xFF4F7FE8)),
      (TripSection.expenses, 'Expenses', Icons.account_balance_wallet_rounded, AppColors.tileLavender, AppColors.primaryPurple),
      (TripSection.packing, 'Packing', Icons.luggage_rounded, AppColors.tileMint, AppColors.success),
      (TripSection.polls, 'Polls', Icons.how_to_vote_rounded, AppColors.tileButter, Color(0xFFB86A12)),
      (TripSection.notes, 'Notes', Icons.sticky_note_2_rounded, AppColors.tilePeach, AppColors.coralDark),
      (TripSection.chat, 'Group chat', Icons.chat_bubble_rounded, AppColors.tilePink, Color(0xFF9B4DCA)),
    ];

    final rows = <Widget>[];
    for (var i = 0; i < tools.length; i += 2) {
      rows.add(
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
          child: Row(
            children: [
              Expanded(child: _ToolTile(spec: tools[i], onOpen: onOpen)),
              const SizedBox(width: 12),
              Expanded(child: _ToolTile(spec: tools[i + 1], onOpen: onOpen)),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

class _ToolTile extends StatelessWidget {
  final (TripSection, String, IconData, Color, Color) spec;
  final ValueChanged<TripSection> onOpen;
  const _ToolTile({required this.spec, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (section, label, icon, tile, color) = spec;
    return PlayCard(
      onTap: () => onOpen(section),
      color: p.tile(tile),
      radius: 16,
      shadowDepth: 3,
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      child: Row(
        children: [
          IconBox(
            icon: icon,
            color: color,
            background: p.isDark ? color.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.75),
            size: 36,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelMedium.copyWith(color: p.textPrimary, fontWeight: FontWeight.w800),
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 20, color: p.textSecondary),
        ],
      ),
    );
  }
}

/// Today's plans while the trip is on; day 1's plans before it starts.
class _TodayPlans extends ConsumerWidget {
  final TripEntity trip;
  final VoidCallback onOpenPlan;
  const _TodayPlans({required this.trip, required this.onOpenPlan});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final items = ref.watch(itineraryProvider(trip.id)).valueOrNull;
    final day = trip.isOngoing ? AppFormatters.dateOnly(DateTime.now()) : trip.days.first;
    final dayItems = (items ?? const <ItineraryItemEntity>[])
        .where((i) => AppFormatters.dateOnly(i.date) == day)
        .toList();
    final label = trip.isOngoing
        ? 'Today · ${DateFormat('MMM d').format(day)}'
        : 'Day 1 · ${DateFormat('MMM d').format(day)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          eyebrow: label,
          title: trip.isOngoing ? 'On the itinerary' : 'First day plans',
          actionLabel: 'Full schedule',
          onAction: onOpenPlan,
        ),
        const SizedBox(height: 12),
        if (items == null)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (dayItems.isEmpty)
          PlayCard(
            onTap: () => showActivitySheet(context, trip: trip, initialDate: day),
            shadowDepth: 3,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                IconBox(icon: Icons.add_rounded, color: p.brand),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Nothing planned for this day yet — tap to add a plan',
                    style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
                  ),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < dayItems.length && i < 4; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Transform.rotate(
              angle: i.isEven ? -0.006 : 0.006,
              child: _MiniPlan(
                item: dayItems[i],
                onTap: () => showActivitySheet(context, trip: trip, existing: dayItems[i]),
              ),
            ),
          ],
      ],
    );
  }
}

class _MiniPlan extends StatelessWidget {
  final ItineraryItemEntity item;
  final VoidCallback onTap;
  const _MiniPlan({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = AppColors.getCategoryColor(item.category);
    final start = item.startTime;
    final location = item.location?.trim() ?? '';

    return PlayCard(
      onTap: onTap,
      radius: 14,
      shadowDepth: 3,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Row(
        children: [
          SizedBox(
            width: 54,
            child: Text(
              start != null ? AppFormatters.time(start) : 'Anytime',
              style: AppTypography.caption.copyWith(color: p.textPrimary, fontWeight: FontWeight.w800),
            ),
          ),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSmall.copyWith(color: p.textPrimary, fontWeight: FontWeight.w800),
                ),
                if (location.isNotEmpty)
                  Text(
                    location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 10.5),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TagPill(
            text: item.category,
            background: color.withValues(alpha: p.isDark ? 0.22 : 0.13),
            foreground: p.isDark ? p.textPrimary : color,
          ),
        ],
      ),
    );
  }
}
