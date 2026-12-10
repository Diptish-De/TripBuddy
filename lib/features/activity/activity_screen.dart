import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/tb.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui.dart';
import '../../core/widgets/user_avatar.dart';
import '../auth/presentation/providers/auth_provider.dart';
import '../shell/shell_providers.dart';
import '../trips/domain/trip_entity.dart';
import '../trips/presentation/screens/trip_tab.dart';
import '../trips/presentation/trip_navigation.dart';
import 'activity_feed.dart';

enum _Filter { all, mentions, mine }

/// "Activity" tab: everything friends did in the current trip.
class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  _Filter _filter = _Filter.all;

  void _open(TripEntity trip, ActivityItem item) {
    final section = switch (item.kind) {
      ActivityKind.plan => TripSection.itinerary,
      ActivityKind.expense || ActivityKind.payback => TripSection.expenses,
      ActivityKind.poll => TripSection.polls,
      ActivityKind.note => TripSection.notes,
      ActivityKind.member => TripSection.members,
      ActivityKind.packing => TripSection.packing,
      ActivityKind.mention => TripSection.chat,
    };
    openTripSection(context, ref, trip, section);
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(currentTripProvider);
    if (trip == null) return const TripTab();
    final me = ref.watch(currentUserIdProvider);
    final all = ref.watch(activityFeedProvider(trip.id));
    final items = switch (_filter) {
      _Filter.all => all,
      _Filter.mentions => all.where((i) => i.kind == ActivityKind.mention).toList(),
      _Filter.mine => all.where((i) => i.actorId == me).toList(),
    };

    final children = <Widget>[];
    DateTime? day;
    for (final item in items) {
      final d = AppFormatters.dateOnly(item.at);
      if (d != day) {
        children.add(TbDateLabel(_dayLabel(d)));
        day = d;
      }
      children.add(_FeedRow(item: item, isMe: item.actorId == me, onTap: () => _open(trip, item)));
    }

    return TbDotted(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
          children: [
            TbPageHeader(
              eyebrow: 'Stay in the loop · ${trip.name}',
              title: 'Activity',
              action: TbRoundButton(
                icon: 'check',
                tooltip: 'Mark all as seen',
                bordered: true,
                onTap: () {
                  ref.read(activitySeenProvider(trip.id).notifier).markSeen();
                  showSnack(context, "You're all caught up");
                },
              ),
            ),
            TbFilterTabs<_Filter>(
              options: const [
                (_Filter.all, 'All activity'),
                (_Filter.mentions, 'Mentions'),
                (_Filter.mine, 'Mine'),
              ],
              selected: _filter,
              onChanged: (f) => setState(() => _filter = f),
            ),
            if (children.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 46),
                child: Column(
                  children: [
                    const Text('🔔', style: TextStyle(fontSize: 38)),
                    const SizedBox(height: 8),
                    Text(
                      switch (_filter) {
                        _Filter.all => 'Nothing has happened yet',
                        _Filter.mentions => 'No mentions yet',
                        _Filter.mine => "You haven't added anything yet",
                      },
                      textAlign: TextAlign.center,
                      style: TB.h(18),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _filter == _Filter.mentions
                          ? 'When a friend writes your name in the group chat, it shows up here.'
                          : 'Plans, expenses, votes and packing from everyone in the trip show up here.',
                      textAlign: TextAlign.center,
                      style: TB.t(13, color: TB.muted),
                    ),
                  ],
                ),
              )
            else
              ...children,
          ],
        ),
      ),
    );
  }

  static String _dayLabel(DateTime d) {
    final today = AppFormatters.dateOnly(DateTime.now());
    if (d == today) return 'Today';
    if (d == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('EEE, MMM d').format(d);
  }
}

class _FeedRow extends StatelessWidget {
  final ActivityItem item;
  final bool isMe;
  final VoidCallback onTap;
  const _FeedRow({required this.item, required this.isMe, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = isMe ? 'You' : item.actorName.split(' ').first;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: TB.border))),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                UserAvatar(name: item.actorName, seed: item.actorId, size: 40),
                Positioned(
                  right: -4,
                  bottom: -3,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: const [BoxShadow(color: Color(0x24213050), blurRadius: 8, offset: Offset(0, 2))],
                    ),
                    child: Center(child: TbIcon(item.icon, size: 13, color: TB.blue)),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: name, style: const TextStyle(fontWeight: FontWeight.w800)),
                      TextSpan(text: ' ${item.before}'),
                      if (item.highlight != null)
                        TextSpan(text: ' ${item.highlight}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (item.after.isNotEmpty) TextSpan(text: ' ${item.after}'),
                    ]),
                    style: TB.t(13, height: 1.45),
                  ),
                  const SizedBox(height: 3),
                  Text(timeAgo(item.at), style: TB.t(11, color: TB.faint)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const TbIcon('arrow', size: 18, color: Color(0xFFA3ABBA)),
          ],
        ),
      ),
    );
  }
}
