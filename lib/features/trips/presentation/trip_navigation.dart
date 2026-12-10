import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/tb.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/ui.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../../chat/presentation/screens/chat_screen.dart';
import '../../itinerary/presentation/screens/itinerary_screen.dart';
import '../../packing/presentation/screens/packing_screen.dart';
import '../../shell/shell_providers.dart';
import '../../voting/presentation/screens/polls_screen.dart';
import '../domain/trip_entity.dart';
import 'providers/trip_provider.dart';
import 'widgets/members_sheet.dart';
import 'widgets/trip_sheets.dart';
import 'widgets/trip_visuals.dart';

enum TripSection { itinerary, expenses, packing, polls, notes, chat, members, invite }

/// Opens one part of a trip: a full page for plans/packing/polls/chat, the
/// Expenses tab, or a sheet.
void openTripSection(BuildContext context, WidgetRef ref, TripEntity trip, TripSection section) {
  void push(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  switch (section) {
    case TripSection.itinerary:
      push(ItineraryScreen(tripId: trip.id));
    case TripSection.packing:
      push(PackingScreen(tripId: trip.id));
    case TripSection.polls:
      push(PollsScreen(tripId: trip.id));
    case TripSection.notes:
      push(PollsScreen(tripId: trip.id, showNotes: true));
    case TripSection.chat:
      push(ChatScreen(tripId: trip.id));
    case TripSection.expenses:
      openTripTab(ref, trip.id, tab: ShellTab.expenses);
    case TripSection.members:
      showMembersSheet(context, trip);
    case TripSection.invite:
      showInviteSheet(context, trip);
  }
}

/// The trip "…" menu: invite, members, switch trip, edit, leave/delete.
class TripMenuButton extends ConsumerWidget {
  final TripEntity trip;
  final Widget child;
  const TripMenuButton({super.key, required this.trip, required this.child});

  Future<void> _onSelected(BuildContext context, WidgetRef ref, String action) async {
    switch (action) {
      case 'invite':
        await showInviteSheet(context, trip);
      case 'members':
        await showMembersSheet(context, trip);
      case 'switch':
        await showTripPickerSheet(context);
      case 'edit':
        await showTripFormSheet(context, existing: trip);
      case 'leave':
        final ok = await confirmAction(
          context,
          title: 'Leave ${trip.name}?',
          message: "You'll stop seeing this trip. You can rejoin later with the invite code.",
          confirmLabel: 'Leave',
          destructive: true,
        );
        if (!ok || !context.mounted) return;
        final left = await runGuarded(context, () => ref.read(tripsProvider.notifier).leaveTrip(trip.id));
        if (left) ref.read(shellTabProvider.notifier).state = ShellTab.home;
      case 'delete':
        final ok = await confirmAction(
          context,
          title: 'Delete ${trip.name}?',
          message: 'This permanently deletes the trip for everyone — plans, expenses, notes and chat.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (!ok || !context.mounted) return;
        final deleted = await runGuarded(context, () => ref.read(tripsProvider.notifier).deleteTrip(trip.id));
        if (deleted) ref.read(shellTabProvider.notifier).state = ShellTab.home;
    }
  }

  PopupMenuItem<String> _item(String value, String icon, String label, {bool danger = false}) {
    final color = danger ? TB.red : TB.navy;
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          TbIcon(icon, size: 19, color: color),
          const SizedBox(width: 12),
          Text(label, style: TB.t(14, color: color, weight: FontWeight.w600)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUserIdProvider);
    final isCreator = trip.createdBy == uid;
    final tripCount = ref.watch(tripsProvider).valueOrNull?.length ?? 0;
    return PopupMenuButton<String>(
      tooltip: 'Trip options',
      padding: EdgeInsets.zero,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (v) => _onSelected(context, ref, v),
      itemBuilder: (_) => [
        _item('invite', 'qr', 'Invite with QR code'),
        _item('members', 'users', 'Members (${trip.members.length})'),
        if (tripCount > 1) _item('switch', 'trips', 'Switch trip'),
        if (trip.isAdmin(uid)) _item('edit', 'edit', 'Edit trip & budget'),
        if (!isCreator) _item('leave', 'logout', 'Leave trip', danger: true),
        if (isCreator) _item('delete', 'trash', 'Delete trip', danger: true),
      ],
      child: child,
    );
  }
}

/// Pick which trip the Trips / Expenses / Activity tabs show.
Future<void> showTripPickerSheet(BuildContext context) {
  return showAppSheet(
    context,
    title: 'Your trips',
    builder: (sheetContext) => Consumer(
      builder: (context, ref, _) {
        final trips = ref.watch(tripsProvider).valueOrNull ?? const <TripEntity>[];
        final current = ref.watch(currentTripProvider);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final t in trips)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TbCard(
                  radius: 15,
                  padding: const EdgeInsets.all(13),
                  color: t.id == current?.id ? const Color(0xFFF1EDFF) : Colors.white,
                  borderColor: t.id == current?.id ? TB.blue : null,
                  onTap: () {
                    openTripTab(ref, t.id);
                    Navigator.of(sheetContext).pop();
                  },
                  child: Row(
                    children: [
                      const TbIconBox('trips', tone: TbTone.blue),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TB.t(14, weight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(
                              '${t.destination} · ${AppFormatters.dateRange(t.startDate, t.endDate)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TB.t(12, color: TB.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      TbPill.neutral(tripStatusTag(t)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TbOutlineButton(
                    label: 'New trip',
                    icon: 'plus',
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      showTripFormSheet(context);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TbOutlineButton(
                    label: 'Join trip',
                    icon: 'scan',
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      showJoinTripSheet(context);
                    },
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}
