import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/playful.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../chat/presentation/providers/chat_provider.dart';
import '../../../chat/presentation/widgets/chat_tab.dart';
import '../../../expenses/presentation/providers/expense_provider.dart';
import '../../../expenses/presentation/widgets/expense_sheets.dart';
import '../../../expenses/presentation/widgets/expenses_tab.dart';
import '../../../itinerary/presentation/providers/itinerary_provider.dart';
import '../../../itinerary/presentation/widgets/activity_sheet.dart';
import '../../../itinerary/presentation/widgets/itinerary_tab.dart';
import '../../../notes/presentation/providers/notes_provider.dart';
import '../../../notes/presentation/widgets/notes_tab.dart';
import '../../../packing/presentation/providers/packing_provider.dart';
import '../../../packing/presentation/screens/packing_screen.dart';
import '../../../voting/presentation/providers/voting_provider.dart';
import '../../../voting/presentation/widgets/polls_view.dart';
import '../../domain/trip_entity.dart';
import '../providers/trip_provider.dart';
import '../widgets/members_sheet.dart';
import '../widgets/trip_overview_tab.dart';
import '../widgets/trip_sheets.dart';

class TripDashboardScreen extends ConsumerStatefulWidget {
  final String tripId;
  final bool openInvite;
  const TripDashboardScreen({super.key, required this.tripId, this.openInvite = false});

  @override
  ConsumerState<TripDashboardScreen> createState() => _TripDashboardScreenState();
}

class _TripDashboardScreenState extends ConsumerState<TripDashboardScreen> with WidgetsBindingObserver {
  // Tabs: 0 Trip (overview), 1 Plan, 2 Expenses, 3 Notes & polls, 4 Chat.
  static const _tripTab = 0, _planTab = 1, _expensesTab = 2, _notesTab = 3, _chatTab = 4;

  int _tab = _tripTab;
  bool _notesShowPolls = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.openInvite) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final trip = ref.read(tripByIdProvider(widget.tripId));
        if (trip != null && mounted) showInviteSheet(context, trip);
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Realtime connections can drop in the background; catch up on resume.
    if (state == AppLifecycleState.resumed) _refreshAll();
  }

  Future<void> _refreshAll() async {
    final id = widget.tripId;
    await Future.wait([
      ref.read(tripsProvider.notifier).refresh(),
      ref.read(itineraryProvider(id).notifier).refresh(),
      ref.read(expensesProvider(id).notifier).refresh(),
      ref.read(packingProvider(id).notifier).refresh(),
      ref.read(notesProvider(id).notifier).refresh(),
      ref.read(votingProvider(id).notifier).refresh(),
      ref.read(chatProvider(id).notifier).refresh(),
    ]);
  }

  void _openSection(TripSection section) {
    switch (section) {
      case TripSection.itinerary:
        setState(() => _tab = _planTab);
      case TripSection.expenses:
        setState(() => _tab = _expensesTab);
      case TripSection.packing:
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => PackingScreen(tripId: widget.tripId)));
      case TripSection.polls:
        setState(() {
          _tab = _notesTab;
          _notesShowPolls = true;
        });
      case TripSection.notes:
        setState(() {
          _tab = _notesTab;
          _notesShowPolls = false;
        });
      case TripSection.chat:
        setState(() => _tab = _chatTab);
    }
  }

  Future<void> _onMenu(String action, TripEntity trip) async {
    switch (action) {
      case 'members':
        await showMembersSheet(context, trip);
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
        if (!ok || !mounted) return;
        final router = GoRouter.of(context);
        final left = await runGuarded(context, () => ref.read(tripsProvider.notifier).leaveTrip(trip.id));
        if (left) router.go('/');
      case 'delete':
        final ok = await confirmAction(
          context,
          title: 'Delete ${trip.name}?',
          message: 'This permanently deletes the trip for everyone — plans, expenses, notes and chat.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (!ok || !mounted) return;
        final router = GoRouter.of(context);
        final deleted = await runGuarded(context, () => ref.read(tripsProvider.notifier).deleteTrip(trip.id));
        if (deleted) router.go('/');
    }
  }

  Widget _menuButton(TripEntity trip, {Color? iconColor}) {
    final uid = ref.read(currentUserIdProvider);
    final isCreator = trip.createdBy == uid;
    final isAdmin = trip.isAdmin(uid);
    return PopupMenuButton<String>(
      tooltip: 'Trip options',
      icon: Icon(Icons.more_horiz_rounded, color: iconColor),
      padding: EdgeInsets.zero,
      onSelected: (v) => _onMenu(v, trip),
      itemBuilder: (_) => [
        _menuItem('members', Icons.group_outlined, 'Members (${trip.members.length})'),
        if (isAdmin) _menuItem('edit', Icons.edit_outlined, 'Edit trip'),
        if (!isCreator) _menuItem('leave', Icons.logout_rounded, 'Leave trip', danger: true),
        if (isCreator) _menuItem('delete', Icons.delete_outline_rounded, 'Delete trip', danger: true),
      ],
    );
  }

  /// One floating button for the whole screen (rather than one per tab) so
  /// snack bars push it up instead of covering it.
  Widget? _fab(TripEntity trip) {
    final (IconData, String, VoidCallback)? spec = switch (_tab) {
      _planTab => (Icons.add_rounded, 'Add plan', () => showActivitySheet(context, trip: trip)),
      _expensesTab => (Icons.add_rounded, 'Add expense', () => showAddExpenseSheet(context, trip)),
      _notesTab => _notesShowPolls
          ? (Icons.how_to_vote_rounded, 'New poll', () => showCreatePollSheet(context, trip))
          : (Icons.edit_note_rounded, 'New note', () => showNoteSheet(context, trip: trip)),
      _ => null,
    };
    if (spec == null) return null;
    final (icon, label, onPressed) = spec;
    return FloatingActionButton.extended(
      key: ValueKey(label),
      heroTag: 'trip-fab',
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final trip = ref.watch(tripByIdProvider(widget.tripId));
    final tripsLoading = ref.watch(tripsProvider.select((s) => s.isLoading && !s.hasValue));

    if (trip == null) {
      return Scaffold(
        appBar: AppBar(),
        body: tripsLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.travel_explore_rounded, size: 56, color: p.textTertiary),
                      const SizedBox(height: 16),
                      Text('Trip not found', style: AppTypography.headlineSmall.copyWith(color: p.textPrimary)),
                      const SizedBox(height: 6),
                      Text(
                        'It may have been deleted, or you are no longer a member.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyMedium.copyWith(color: p.textSecondary),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(onPressed: () => context.go('/'), child: const Text('Back to trips')),
                    ],
                  ),
                ),
              ),
      );
    }

    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return PopScope(
      // Back from a tab returns to the trip overview first.
      canPop: _tab == _tripTab,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = _tripTab);
      },
      child: Scaffold(
        appBar: _tab == _tripTab
            ? null
            : AppBar(
                titleSpacing: 0,
                title: InkWell(
                  onTap: () => setState(() => _tab = _tripTab),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          trip.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.headlineSmall.copyWith(color: p.textPrimary, height: 1.2),
                        ),
                        Text(
                          '${trip.destination} · ${AppFormatters.dateRange(trip.startDate, trip.endDate)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  IconButton(
                    tooltip: 'Invite friends',
                    icon: Icon(Icons.person_add_alt_1_rounded, color: p.brand),
                    onPressed: () => showInviteSheet(context, trip),
                  ),
                  _menuButton(trip),
                  const SizedBox(width: 4),
                ],
              ),
        body: DottedBackground(
          child: IndexedStack(
            index: _tab,
            children: [
              TripOverviewTab(
                trip: trip,
                onOpen: _openSection,
                onInvite: () => showInviteSheet(context, trip),
                menuButton: _menuButton(trip, iconColor: AppColors.ink),
              ),
              ItineraryTab(trip: trip),
              ExpensesTab(trip: trip),
              NotesTab(
                trip: trip,
                showPolls: _notesShowPolls,
                onShowPollsChanged: (v) => setState(() => _notesShowPolls = v),
              ),
              ChatTab(trip: trip, isActive: _tab == _chatTab),
            ],
          ),
        ),
        floatingActionButton: keyboardOpen ? null : _fab(trip),
        bottomNavigationBar: keyboardOpen
            ? null
            : DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: p.isDark ? p.border : const Color(0xFFDCD2E7), width: 1.5)),
                ),
                child: NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.explore_outlined),
                      selectedIcon: Icon(Icons.explore_rounded),
                      label: 'Trip',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.map_outlined),
                      selectedIcon: Icon(Icons.map_rounded),
                      label: 'Plan',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.account_balance_wallet_outlined),
                      selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                      label: 'Expenses',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.sticky_note_2_outlined),
                      selectedIcon: Icon(Icons.sticky_note_2_rounded),
                      label: 'Notes',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.chat_bubble_outline_rounded),
                      selectedIcon: Icon(Icons.chat_bubble_rounded),
                      label: 'Chat',
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label, {bool danger = false}) {
    final p = context.palette;
    final color = danger ? AppColors.error : p.textPrimary;
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: danger ? AppColors.error : p.textSecondary),
          const SizedBox(width: 12),
          Text(label, style: AppTypography.bodyMedium.copyWith(color: color)),
        ],
      ),
    );
  }
}
