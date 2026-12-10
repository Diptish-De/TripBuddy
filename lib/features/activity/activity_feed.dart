import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/tb.dart';
import '../auth/presentation/providers/auth_provider.dart';
import '../chat/presentation/providers/chat_provider.dart';
import '../expenses/presentation/providers/expense_provider.dart';
import '../itinerary/presentation/providers/itinerary_provider.dart';
import '../notes/presentation/providers/notes_provider.dart';
import '../packing/presentation/providers/packing_provider.dart';
import '../trips/presentation/providers/trip_provider.dart';
import '../voting/presentation/providers/voting_provider.dart';

/// What an activity row points at (and which icon it shows).
enum ActivityKind { plan, expense, payback, poll, note, member, packing, mention }

/// One line in the activity feed, e.g. "**Alex** added **Boat tour** to the itinerary".
class ActivityItem {
  final String actorId;
  final String actorName;
  final String before; // text after the name
  final String? highlight; // bold part
  final String after;
  final DateTime at;
  final ActivityKind kind;

  const ActivityItem({
    required this.actorId,
    required this.actorName,
    required this.before,
    this.highlight,
    this.after = '',
    required this.at,
    required this.kind,
  });

  String get icon => switch (kind) {
        ActivityKind.plan => 'calendar',
        ActivityKind.expense || ActivityKind.payback => 'wallet',
        ActivityKind.poll => 'vote',
        ActivityKind.note => 'note',
        ActivityKind.member => 'users',
        ActivityKind.packing => 'bag',
        ActivityKind.mention => 'message',
      };
}

/// Everything that happened in a trip, newest first. Built from the trip's
/// own data, so it is always in sync with what friends added.
final activityFeedProvider = Provider.autoDispose.family<List<ActivityItem>, String>((ref, tripId) {
  final trip = ref.watch(tripByIdProvider(tripId));
  if (trip == null) return const [];
  final me = ref.watch(currentUserIdProvider);
  final names = trip.memberNames;
  String nameOf(String id) => id == me ? 'You' : (names[id] ?? 'A former member');

  final items = <ActivityItem>[];

  for (final m in trip.members) {
    items.add(ActivityItem(
      actorId: m.userId,
      actorName: nameOf(m.userId),
      before: m.userId == trip.createdBy ? ' created the trip' : ' joined the trip',
      at: m.joinedAt,
      kind: ActivityKind.member,
    ));
  }

  for (final i in ref.watch(itineraryProvider(tripId)).valueOrNull ?? const []) {
    items.add(ActivityItem(
      actorId: i.addedBy,
      actorName: nameOf(i.addedBy),
      before: ' added ',
      highlight: i.title,
      after: ' to the itinerary',
      at: i.createdAt,
      kind: ActivityKind.plan,
    ));
  }

  for (final e in ref.watch(expensesProvider(tripId)).valueOrNull ?? const []) {
    if (e.isPersonal) continue;
    if (e.isSettlement) {
      final to = e.splits.isEmpty ? '' : nameOf(e.splits.first.userId);
      items.add(ActivityItem(
        actorId: e.paidBy,
        actorName: nameOf(e.paidBy),
        before: ' paid back $to ',
        highlight: TB.money(e.amount),
        at: e.createdAt,
        kind: ActivityKind.payback,
      ));
    } else {
      items.add(ActivityItem(
        actorId: e.paidBy,
        actorName: nameOf(e.paidBy),
        before: ' paid ',
        highlight: TB.money(e.amount),
        after: ' for ${e.title}',
        at: e.createdAt,
        kind: ActivityKind.expense,
      ));
    }
  }

  for (final p in ref.watch(votingProvider(tripId)).valueOrNull ?? const []) {
    items.add(ActivityItem(
      actorId: p.createdBy,
      actorName: nameOf(p.createdBy),
      before: ' started a poll: ',
      highlight: p.question,
      at: p.createdAt,
      kind: ActivityKind.poll,
    ));
  }

  for (final n in ref.watch(notesProvider(tripId)).valueOrNull ?? const []) {
    items.add(ActivityItem(
      actorId: n.addedBy,
      actorName: nameOf(n.addedBy),
      before: ' added a note: ',
      highlight: n.title,
      at: n.createdAt,
      kind: ActivityKind.note,
    ));
  }

  for (final p in ref.watch(packingProvider(tripId)).valueOrNull ?? const []) {
    items.add(ActivityItem(
      actorId: p.addedBy,
      actorName: nameOf(p.addedBy),
      before: ' added ',
      highlight: p.itemName,
      after: ' to the packing list',
      at: p.createdAt,
      kind: ActivityKind.packing,
    ));
  }

  // Chat messages that mention you by first name or @name.
  final myName = ref.watch(currentUserProvider)?.firstName.toLowerCase() ?? '';
  if (myName.length >= 2) {
    final pattern = RegExp('(^|[^a-z])@?${RegExp.escape(myName)}([^a-z]|\$)', caseSensitive: false);
    for (final m in ref.watch(chatProvider(tripId)).valueOrNull ?? const []) {
      if (m.userId == me || m.messageType == 'system' || !pattern.hasMatch(m.content)) continue;
      final text = m.content.length > 60 ? '${m.content.substring(0, 60)}…' : m.content;
      items.add(ActivityItem(
        actorId: m.userId,
        actorName: nameOf(m.userId),
        before: ' mentioned you: ',
        highlight: '“$text”',
        at: m.createdAt,
        kind: ActivityKind.mention,
      ));
    }
  }

  items.sort((a, b) => b.at.compareTo(a.at));
  return items;
});

/// When you last opened the Activity tab for a trip (for the red dot).
class ActivitySeenNotifier extends StateNotifier<DateTime?> {
  ActivitySeenNotifier(this.tripId) : super(null) {
    _load();
  }

  final String tripId;
  String get _key => 'activity_seen_$tripId';
  bool _loaded = false;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_key);
    _loaded = true;
    if (mounted && state == null) {
      // First launch: don't flag the whole history as new.
      state = ms == null ? DateTime.now() : DateTime.fromMillisecondsSinceEpoch(ms);
      if (ms == null) await prefs.setInt(_key, state!.millisecondsSinceEpoch);
    }
  }

  Future<void> markSeen() async {
    final now = DateTime.now();
    state = now;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, now.millisecondsSinceEpoch);
  }

  bool get loaded => _loaded;
}

final activitySeenProvider = StateNotifierProvider.family<ActivitySeenNotifier, DateTime?, String>(
  (ref, tripId) => ActivitySeenNotifier(tripId),
);

/// True when friends did something since you last looked.
final hasUnseenActivityProvider = Provider.autoDispose.family<bool, String>((ref, tripId) {
  final seen = ref.watch(activitySeenProvider(tripId));
  if (seen == null) return false;
  final me = ref.watch(currentUserIdProvider);
  return ref.watch(activityFeedProvider(tripId)).any((i) => i.actorId != me && i.at.isAfter(seen));
});

/// "12 min", "3 hr", "Yesterday", "Dec 4".
String timeAgo(DateTime at) {
  final diff = DateTime.now().difference(at);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min';
  if (diff.inHours < 24) return '${diff.inHours} hr';
  if (diff.inDays == 1) return 'Yesterday';
  if (diff.inDays < 7) return '${diff.inDays} days';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${months[at.month - 1]} ${at.day}';
}
