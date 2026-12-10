import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/links.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/async_content.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../../trips/presentation/widgets/trip_visuals.dart';
import '../../domain/itinerary_item_entity.dart';
import '../providers/itinerary_provider.dart';
import 'activity_sheet.dart';

class ItineraryTab extends ConsumerWidget {
  final TripEntity trip;
  const ItineraryTab({super.key, required this.trip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(itineraryProvider(trip.id));
    final notifier = ref.read(itineraryProvider(trip.id).notifier);

    return AsyncContent<List<ItineraryItemEntity>>(
        value: async,
        onRetry: notifier.refresh,
        builder: (items) {
          final byDay = <DateTime, List<ItineraryItemEntity>>{};
          for (final item in items) {
            byDay.putIfAbsent(AppFormatters.dateOnly(item.date), () => []).add(item);
          }
          final tripDays = trip.days;
          final otherDays = byDay.keys.where((d) => !tripDays.contains(d)).toList()..sort();

          return RefreshIndicator(
            onRefresh: () => pullRefresh(context, () => notifier.refresh(throwOnError: true)),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              children: [
                _TripOverviewCard(trip: trip, planCount: items.length),
                const SizedBox(height: 8),
                for (final day in tripDays)
                  _DaySection(
                    trip: trip,
                    day: day,
                    items: byDay[day] ?? const [],
                    onAdd: () => showActivitySheet(context, trip: trip, initialDate: day),
                  ),
                for (final day in otherDays)
                  _DaySection(
                    trip: trip,
                    day: day,
                    items: byDay[day]!,
                    onAdd: () => showActivitySheet(context, trip: trip, initialDate: day),
                  ),
              ],
            ),
          );
        },
    );
  }
}

class _TripOverviewCard extends StatelessWidget {
  final TripEntity trip;
  final int planCount;
  const _TripOverviewCard({required this.trip, required this.planCount});

  @override
  Widget build(BuildContext context) {
    final String headline;
    final String sub;
    if (trip.isOngoing) {
      headline = 'Day ${trip.currentDayNumber} of ${trip.durationDays}';
      sub = 'Enjoy the trip! 🎉';
    } else if (trip.isUpcoming) {
      final d = trip.daysUntilStart;
      headline = d == 1 ? 'Starts tomorrow' : 'Starts in $d days';
      sub = AppFormatters.tripDuration(trip.startDate, trip.endDate);
    } else {
      headline = 'Trip completed';
      sub = AppFormatters.tripDuration(trip.startDate, trip.endDate);
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.tripGradient(trip.id),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -14,
            top: -14,
            child: Icon(tripIcon(trip), size: 96, color: Colors.white.withValues(alpha: 0.14)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                headline,
                style: AppTypography.headlineMedium.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(sub, style: AppTypography.bodySmall.copyWith(color: Colors.white.withValues(alpha: 0.9))),
              if (trip.description != null && trip.description!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  trip.description!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(color: Colors.white.withValues(alpha: 0.92)),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  AvatarStack(
                    people: [for (final m in trip.members) AvatarInfo(id: m.userId, name: m.displayName)],
                    size: 26,
                    ringColor: Colors.white.withValues(alpha: 0.85),
                  ),
                  const Spacer(),
                  GlassPill(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.event_note_rounded),
                        const SizedBox(width: 5),
                        Text(AppFormatters.plural(planCount, 'plan')),
                      ],
                    ),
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

class _DaySection extends StatelessWidget {
  final TripEntity trip;
  final DateTime day;
  final List<ItineraryItemEntity> items;
  final VoidCallback onAdd;

  const _DaySection({required this.trip, required this.day, required this.items, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dayNumber = trip.dayNumberOf(day);
    final inTrip = dayNumber >= 1 && dayNumber <= trip.durationDays;
    final isToday = AppFormatters.dateOnly(DateTime.now()) == day;

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  gradient: inTrip ? AppColors.primaryGradient : null,
                  color: inTrip ? null : p.surfaceHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  inTrip ? 'Day $dayNumber' : (dayNumber < 1 ? 'Before' : 'After'),
                  style: AppTypography.labelSmall.copyWith(
                    color: inTrip ? Colors.white : p.textSecondary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        AppFormatters.dateWithDay(day),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLarge.copyWith(color: p.textPrimary),
                      ),
                    ),
                    if (isToday) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'TODAY',
                          style: AppTypography.overline.copyWith(color: AppColors.success, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Add to this day',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.add_circle_outline_rounded, color: p.textTertiary, size: 22),
                onPressed: onAdd,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (items.isEmpty)
            InkWell(
              onTap: onAdd,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                child: Text(
                  'Nothing planned yet — tap to add',
                  style: AppTypography.bodySmall.copyWith(color: p.textTertiary),
                ),
              ),
            )
          else
            for (var i = 0; i < items.length; i++)
              _TimelineItem(trip: trip, item: items[i], isLast: i == items.length - 1),
        ],
      ),
    );
  }
}

class _TimelineItem extends ConsumerWidget {
  final TripEntity trip;
  final ItineraryItemEntity item;
  final bool isLast;

  const _TimelineItem({required this.trip, required this.item, required this.isLast});

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await confirmAction(
      context,
      title: 'Delete "${item.title}"?',
      message: 'This removes it from the plan for everyone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (ok && context.mounted) {
      await runGuarded(context, () => ref.read(itineraryProvider(trip.id).notifier).removeItem(item.id));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final color = AppColors.getCategoryColor(item.category);
    final start = item.startTime;
    final end = item.endTime;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 58,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                start != null ? AppFormatters.time(start) : 'Anytime',
                textAlign: TextAlign.right,
                style: AppTypography.caption.copyWith(
                  color: start != null ? p.textSecondary : p.textTertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          SizedBox(
            width: 26,
            child: Column(
              children: [
                const SizedBox(height: 16),
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    border: Border.all(color: p.background, width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 2, color: p.border)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => showActivitySheet(context, trip: trip, existing: item),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: p.isDark ? 0.18 : 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(AppColors.getCategoryIcon(item.category), size: 18, color: color),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: AppTypography.labelLarge.copyWith(color: p.textPrimary),
                              ),
                              if (end != null && start != null)
                                Text(
                                  'until ${AppFormatters.time(end)}',
                                  style: AppTypography.caption.copyWith(color: p.textTertiary),
                                ),
                              if (item.description != null && item.description!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  item.description!,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
                                ),
                              ],
                              if (item.location != null && item.location!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                InkWell(
                                  onTap: () => openInMaps(context, item.location!),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.place_rounded, size: 14, color: p.brand),
                                      const SizedBox(width: 3),
                                      Flexible(
                                        child: Text(
                                          item.location!,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.caption.copyWith(
                                            color: p.brand,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'More',
                          icon: Icon(Icons.more_vert_rounded, size: 20, color: p.textTertiary),
                          onSelected: (v) {
                            if (v == 'edit') showActivitySheet(context, trip: trip, existing: item);
                            if (v == 'maps') openInMaps(context, item.location!);
                            if (v == 'delete') _delete(context, ref);
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'edit', child: Text('Edit')),
                            if (item.location != null && item.location!.isNotEmpty)
                              const PopupMenuItem(value: 'maps', child: Text('Open in Maps')),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete', style: TextStyle(color: AppColors.error)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
