import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../trips/domain/trip_entity.dart';
import '../trips/presentation/providers/trip_provider.dart';

/// Bottom-bar tabs, in order.
enum ShellTab { home, trips, expenses, activity, profile }

final shellTabProvider = StateProvider<ShellTab>((ref) => ShellTab.home);

/// The trip the Trips / Expenses / Activity tabs show. Remembered between launches.
class CurrentTripIdNotifier extends StateNotifier<String?> {
  static const _key = 'current_trip_id';

  CurrentTripIdNotifier() : super(null) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (mounted && state == null && saved != null) state = saved;
  }

  Future<void> select(String tripId) async {
    state = tripId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, tripId);
  }
}

final currentTripIdProvider = StateNotifierProvider<CurrentTripIdNotifier, String?>(
  (ref) => CurrentTripIdNotifier(),
);

/// The selected trip, or the most relevant one: happening now, then the next
/// upcoming, then the most recent.
final currentTripProvider = Provider<TripEntity?>((ref) {
  final trips = ref.watch(tripsProvider).valueOrNull ?? const <TripEntity>[];
  if (trips.isEmpty) return null;
  final saved = ref.watch(currentTripIdProvider);
  final chosen = trips.where((t) => t.id == saved).firstOrNull;
  return chosen ?? defaultTrip(trips);
});

TripEntity? defaultTrip(List<TripEntity> trips) {
  if (trips.isEmpty) return null;
  final ongoing = trips.where((t) => t.isOngoing).toList();
  if (ongoing.isNotEmpty) return ongoing.first;
  final upcoming = trips.where((t) => t.isUpcoming).toList()..sort((a, b) => a.startDate.compareTo(b.startDate));
  if (upcoming.isNotEmpty) return upcoming.first;
  final past = [...trips]..sort((a, b) => b.endDate.compareTo(a.endDate));
  return past.first;
}

/// Opens a trip in the Trips tab (or another [tab]).
void openTripTab(WidgetRef ref, String tripId, {ShellTab tab = ShellTab.trips}) {
  ref.read(currentTripIdProvider.notifier).select(tripId);
  ref.read(shellTabProvider.notifier).state = tab;
}
