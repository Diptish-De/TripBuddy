import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/illustrations.dart';
import '../../../../core/widgets/playful.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../domain/trip_entity.dart';
import 'trip_visuals.dart';

/// Compact trip row used in the home list.
class TripCard extends StatelessWidget {
  final TripEntity trip;
  final VoidCallback onTap;

  const TripCard({super.key, required this.trip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final statusColor = tripStatusColor(trip);
    final muted = trip.isPast;

    return PlayCard(
      onTap: onTap,
      radius: 20,
      shadowDepth: 4,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Opacity(
            opacity: muted ? 0.6 : 1,
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: p.tile(AppColors.tripTile(trip.id)),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.cardBorder, width: 1.5),
              ),
              child: Icon(tripIcon(trip), color: p.isDark ? p.textPrimary : AppColors.ink, size: 28),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        trip.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headlineSmall.copyWith(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w900,
                          fontSize: 16.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: p.isDark ? 0.2 : 0.14),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        tripStatusLabel(trip),
                        style: AppTypography.caption.copyWith(
                          color: trip.isUpcoming && !p.isDark ? AppColors.coralDark : statusColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(Icons.place_outlined, size: 14, color: p.textTertiary),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        trip.destination,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    AvatarStack(
                      people: [for (final m in trip.members) AvatarInfo(id: m.userId, name: m.displayName)],
                      size: 24,
                      maxVisible: 3,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppFormatters.dateRange(trip.startDate, trip.endDate),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(color: p.textTertiary),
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

/// Big card highlighting the next / current trip (the design's hero card).
class NextTripHero extends StatelessWidget {
  final TripEntity trip;
  final VoidCallback onTap;

  const NextTripHero({super.key, required this.trip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ongoing = trip.isOngoing;
    final days = trip.daysUntilStart;
    final String countdown;
    if (ongoing) {
      countdown = 'Day ${trip.currentDayNumber} of ${trip.durationDays}';
    } else if (days <= 0) {
      countdown = 'Starts today';
    } else if (days == 1) {
      countdown = 'Tomorrow';
    } else {
      countdown = 'In $days days';
    }

    return PlayCard(
      onTap: onTap,
      radius: 24,
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            // Grows with the system text size so the title never gets cut off.
            height: MediaQuery.textScalerOf(context).scale(196).clamp(196, 280).toDouble(),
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
                      colors: [Color(0x003D2D80), Color(0x9930204D)],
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
                            child: TagPill(
                              text: countdown,
                              background: AppColors.butter,
                              foreground: const Color(0xFF493E22),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(color: AppColors.coral, shape: BoxShape.circle),
                            child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        ongoing ? 'Happening now' : 'Your next adventure',
                        style: AppTypography.bodySmall.copyWith(color: Colors.white.withValues(alpha: 0.82)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        trip.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.displaySmall.copyWith(color: Colors.white, height: 1.1),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.calendar_today_rounded, size: 14, color: Colors.white),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${AppFormatters.dateRange(trip.startDate, trip.endDate)}  ·  '
                              '${AppFormatters.plural(trip.durationDays, 'day')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelSmall.copyWith(color: Colors.white),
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
            height: 60,
            color: p.isDark ? p.surface : const Color(0xFFFFFDFB),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                AvatarStack(
                  people: [for (final m in trip.members) AvatarInfo(id: m.userId, name: m.displayName)],
                  size: 30,
                  maxVisible: 3,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    AppFormatters.plural(trip.members.length, 'traveler'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSmall.copyWith(color: p.textPrimary, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(color: AppColors.mint, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          trip.destination,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600),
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
    );
  }
}
