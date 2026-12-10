import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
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

    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              Opacity(
                opacity: muted ? 0.6 : 1,
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    gradient: AppColors.tripGradient(trip.id),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(tripIcon(trip), color: Colors.white, size: 30),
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
                            style: AppTypography.labelLarge.copyWith(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: p.isDark ? 0.16 : 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            tripStatusLabel(trip),
                            style: AppTypography.caption.copyWith(
                              color: trip.isUpcoming && !p.isDark ? const Color(0xFF0284A8) : statusColor,
                              fontWeight: FontWeight.w700,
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
                          size: 22,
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
        ),
      ),
    );
  }
}

/// Big gradient card highlighting the next / current trip.
class NextTripHero extends StatelessWidget {
  final TripEntity trip;
  final VoidCallback onTap;

  const NextTripHero({super.key, required this.trip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ongoing = trip.isOngoing;
    final days = trip.daysUntilStart;

    final String bigNumber;
    final String bigLabel;
    if (ongoing) {
      bigNumber = '${trip.currentDayNumber}';
      bigLabel = 'of ${trip.durationDays} days';
    } else if (days == 0) {
      bigNumber = '0';
      bigLabel = 'days to go';
    } else {
      bigNumber = '$days';
      bigLabel = days == 1 ? 'day to go' : 'days to go';
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 196,
        decoration: BoxDecoration(
          gradient: AppColors.tripGradient(trip.id),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: AppColors.tripGradient(trip.id).colors.first.withValues(alpha: 0.35),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -24,
              bottom: -30,
              child: Icon(
                tripIcon(trip),
                size: 170,
                color: Colors.white.withValues(alpha: 0.13),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: GlassPill(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(ongoing ? Icons.local_fire_department_rounded : Icons.flight_takeoff_rounded),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  ongoing ? 'Happening now' : 'Next adventure',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      AvatarStack(
                        people: [for (final m in trip.members) AvatarInfo(id: m.userId, name: m.displayName)],
                        size: 28,
                        ringColor: Colors.white.withValues(alpha: 0.85),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              trip.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.headlineLarge.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${trip.destination}  ·  ${AppFormatters.dateRange(trip.startDate, trip.endDate)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySmall.copyWith(color: Colors.white.withValues(alpha: 0.88)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            bigNumber,
                            style: AppTypography.displayLarge.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              height: 1,
                            ),
                          ),
                          Text(
                            bigLabel,
                            style: AppTypography.caption.copyWith(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
