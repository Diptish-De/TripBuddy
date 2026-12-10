import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/playful.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../widgets/packing_tab.dart';

/// Shared packing checklist, opened from the trip's "Plan together" tiles.
class PackingScreen extends ConsumerWidget {
  final String tripId;
  const PackingScreen({super.key, required this.tripId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final trip = ref.watch(tripByIdProvider(tripId));
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Packing list', style: AppTypography.headlineSmall.copyWith(color: p.textPrimary, height: 1.2)),
            if (trip != null)
              Text(
                trip.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(color: p.textSecondary),
              ),
          ],
        ),
      ),
      body: DottedBackground(
        child: trip == null
            ? Center(child: Text('Trip not found', style: AppTypography.bodyMedium.copyWith(color: p.textSecondary)))
            : PackingTab(trip: trip),
      ),
      floatingActionButton: trip == null || keyboardOpen
          ? null
          : FloatingActionButton.extended(
              heroTag: 'packing-fab',
              onPressed: () => showAddPackingSheet(context, trip),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add items'),
            ),
    );
  }
}
