import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/trip_entity.dart';

/// Picks a fitting icon for a trip from its name/destination.
IconData tripIcon(TripEntity trip) {
  final text = '${trip.name} ${trip.destination}'.toLowerCase();
  bool has(List<String> words) => words.any(text.contains);

  if (has(['snow', 'ski', 'gulmarg', 'auli', 'switzerland', 'iceland'])) return Icons.ac_unit_rounded;
  if (has(['beach', 'goa', 'island', 'coast', 'andaman', 'bali', 'maldives', 'pondicherry', 'puducherry',
    'gokarna', 'varkala', 'lakshadweep', 'phuket', 'sea'])) {
    return Icons.beach_access_rounded;
  }
  if (has(['mountain', 'hill', 'himalaya', 'manali', 'darjeeling', 'shimla', 'ladakh', 'leh', 'trek',
    'sikkim', 'kashmir', 'spiti', 'kasol', 'mussoorie', 'ooty', 'munnar', 'nainital', 'gangtok',
    'meghalaya', 'shillong', 'kedarnath', 'rishikesh', 'nepal', 'bhutan'])) {
    return Icons.landscape_rounded;
  }
  if (has(['safari', 'forest', 'jungle', 'national park', 'corbett', 'ranthambore', 'kaziranga'])) {
    return Icons.forest_rounded;
  }
  if (has(['desert', 'rajasthan', 'jaisalmer', 'jaipur', 'udaipur', 'jodhpur', 'dubai'])) {
    return Icons.wb_sunny_rounded;
  }
  if (has(['lake', 'river', 'kerala', 'backwater', 'alleppey', 'cruise'])) return Icons.sailing_rounded;
  if (has(['road trip', 'drive', 'bike', 'ride'])) return Icons.two_wheeler_rounded;
  if (has(['mumbai', 'delhi', 'bangalore', 'bengaluru', 'kolkata', 'chennai', 'hyderabad', 'pune', 'city',
    'london', 'paris', 'singapore', 'tokyo', 'new york', 'bangkok'])) {
    return Icons.location_city_rounded;
  }
  if (has(['temple', 'varanasi', 'pilgrim', 'tirupati', 'amritsar'])) return Icons.temple_hindu_rounded;
  return Icons.explore_rounded;
}

/// Short status like "In 12 days", "Day 2 of 5" or "Completed".
String tripStatusLabel(TripEntity trip) {
  if (trip.isOngoing) return 'Day ${trip.currentDayNumber} of ${trip.durationDays}';
  if (trip.isUpcoming) {
    final d = trip.daysUntilStart;
    if (d == 1) return 'Tomorrow';
    return 'In $d days';
  }
  return 'Completed';
}

/// Uppercase status for pills: UPCOMING, LIVE NOW or COMPLETED.
String tripStatusTag(TripEntity trip) {
  if (trip.isOngoing) return 'Live now';
  if (trip.isUpcoming) return 'Upcoming';
  return 'Completed';
}

Color tripStatusColor(TripEntity trip) {
  if (trip.isOngoing) return AppColors.success;
  if (trip.isUpcoming) return AppColors.coral;
  return const Color(0xFF9AA4B5);
}

/// Translucent pill used on top of trip gradients.
class GlassPill extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const GlassPill({super.key, required this.child, this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5)});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
        child: IconTheme.merge(data: const IconThemeData(color: Colors.white, size: 14), child: child),
      ),
    );
  }
}
