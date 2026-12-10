import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/tb.dart';
import '../activity/activity_feed.dart';
import '../activity/activity_screen.dart';
import '../auth/presentation/screens/profile_screen.dart';
import '../expenses/presentation/screens/expenses_screen.dart';
import '../trips/presentation/providers/trip_provider.dart';
import '../trips/presentation/screens/home_screen.dart';
import '../trips/presentation/screens/trip_tab.dart';
import 'shell_providers.dart';

/// The signed-in app: five tabs with the design's bottom bar.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with WidgetsBindingObserver {
  // Tabs are built the first time they are opened, then kept alive.
  final _visited = <ShellTab>{ShellTab.home};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Pick up trips friends invited us to while the app was in the background.
    if (state == AppLifecycleState.resumed) ref.read(tripsProvider.notifier).refresh();
  }

  void _markActivitySeen() {
    final trip = ref.read(currentTripProvider);
    if (trip != null) ref.read(activitySeenProvider(trip.id).notifier).markSeen();
  }

  Widget _page(ShellTab tab) => switch (tab) {
        ShellTab.home => const HomeScreen(),
        ShellTab.trips => const TripTab(),
        ShellTab.expenses => const ExpensesScreen(),
        ShellTab.activity => const ActivityScreen(),
        ShellTab.profile => const ProfileScreen(),
      };

  @override
  Widget build(BuildContext context) {
    final tab = ref.watch(shellTabProvider);
    _visited.add(tab);

    // Leaving or opening Activity clears the red dot.
    ref.listen<ShellTab>(shellTabProvider, (prev, next) {
      if (prev == ShellTab.activity || next == ShellTab.activity) _markActivitySeen();
    });

    return PopScope(
      canPop: tab == ShellTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(shellTabProvider.notifier).state = ShellTab.home;
      },
      child: Scaffold(
        backgroundColor: TB.bg,
        body: IndexedStack(
          index: tab.index,
          children: [
            for (final t in ShellTab.values) _visited.contains(t) ? _page(t) : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: _BottomNav(
          current: tab,
          onTap: (t) => ref.read(shellTabProvider.notifier).state = t,
        ),
      ),
    );
  }
}

class _BottomNav extends ConsumerWidget {
  final ShellTab current;
  final ValueChanged<ShellTab> onTap;
  const _BottomNav({required this.current, required this.onTap});

  static const _items = [
    (ShellTab.home, 'Home', 'home'),
    (ShellTab.trips, 'Trips', 'trips'),
    (ShellTab.expenses, 'Expenses', 'wallet'),
    (ShellTab.activity, 'Activity', 'bell'),
    (ShellTab.profile, 'Profile', 'user'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(currentTripProvider);
    final unseen = trip != null && current != ShellTab.activity && ref.watch(hasUnseenActivityProvider(trip.id));
    final bottom = MediaQuery.viewPaddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(8, 8, 8, bottom > 12 ? bottom : 12),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFDF6),
        border: Border(top: BorderSide(color: Color(0xFFDCD2E7), width: 1.5)),
        boxShadow: [BoxShadow(color: Color(0x1A5A4372), blurRadius: 25, offset: Offset(0, -8))],
      ),
      child: Row(
        children: [
          for (final (tab, label, icon) in _items)
            Expanded(
              child: _NavItem(
                label: label,
                icon: icon,
                active: tab == current,
                dot: tab == ShellTab.activity && unseen,
                onTap: () => onTap(tab),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final String icon;
  final bool active;
  final bool dot;
  final VoidCallback onTap;
  const _NavItem({required this.label, required this.icon, required this.active, required this.dot, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = active ? TB.blue : const Color(0xFF8C95A8);
    return Semantics(
      selected: active,
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 34,
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFFE8E2FF) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    TbIcon(icon, size: 22, color: color),
                    if (dot)
                      Positioned(
                        right: -2,
                        top: -1,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF25757),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TB.t(11, color: color, weight: active ? FontWeight.w700 : FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
