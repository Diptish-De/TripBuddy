import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/illustrations.dart';
import '../../../../core/widgets/playful.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/widgets/profile_sheet.dart';
import '../../../expenses/presentation/providers/expense_provider.dart';
import '../../../packing/presentation/providers/packing_provider.dart';
import '../../domain/trip_entity.dart';
import '../providers/trip_provider.dart';
import '../widgets/trip_card.dart';
import '../widgets/trip_sheets.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with WidgetsBindingObserver {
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

  void _openTrip(TripEntity trip) => context.push('/trip/${trip.id}');

  Future<void> _pullToRefresh() async {
    try {
      await ref.read(tripsProvider.notifier).refresh(throwOnError: true);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 5) return 'Up late';
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tripsAsync = ref.watch(tripsProvider);
    final user = ref.watch(currentUserProvider);
    final isDemo = ref.watch(isDemoModeProvider);
    final trips = tripsAsync.valueOrNull ?? const <TripEntity>[];

    final ongoing = trips.where((t) => t.isOngoing).toList();
    final upcoming = trips.where((t) => t.isUpcoming).toList();
    final past = trips.where((t) => t.isPast).toList().reversed.toList();
    final hero = ongoing.isNotEmpty ? ongoing.first : (upcoming.isNotEmpty ? upcoming.first : null);
    final restOngoing = ongoing.where((t) => t != hero).toList();
    final restUpcoming = upcoming.where((t) => t != hero).toList();

    return Scaffold(
      body: DottedBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _pullToRefresh,
            color: AppColors.primaryPurple,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                // ── Header ──
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 14, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Eyebrow(DateFormat('EEEE, MMM d').format(DateTime.now())),
                              const SizedBox(height: 4),
                              Text(
                                '${_greeting()}, ${AppFormatters.firstName(user?.displayName ?? 'Traveler')}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.headlineLarge.copyWith(color: p.textPrimary),
                              ),
                            ],
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: 'Profile and settings',
                          child: InkWell(
                            onTap: () => showProfileSheet(context),
                            customBorder: const CircleBorder(),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: UserAvatar(
                                name: user?.displayName ?? '?',
                                seed: user?.id,
                                size: 46,
                                borderColor: p.surface,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 300.ms),
                ),

                if (isDemo)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: _DemoBanner(onExit: () => ref.read(authProvider.notifier).logout()),
                    ),
                  ),

                if (tripsAsync.isLoading && !tripsAsync.hasValue)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (tripsAsync.hasError && !tripsAsync.hasValue)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorState(
                      message: friendlyError(tripsAsync.error!),
                      onRetry: () => ref.read(tripsProvider.notifier).refresh(),
                    ),
                  )
                else if (trips.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptyTrips(
                      onCreate: () => showTripFormSheet(context),
                      onJoin: () => showJoinTripSheet(context),
                    ),
                  )
                else ...[
                  if (hero != null) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                        child: _BuddyBanner(trip: hero),
                      ).animate().fadeIn(duration: 350.ms),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                        child: NextTripHero(trip: hero, onTap: () => _openTrip(hero)),
                      ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.06, end: 0),
                    ),
                  ],

                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: GradientButton(
                              text: 'New trip',
                              icon: Icons.add_rounded,
                              height: 52,
                              onPressed: () => showTripFormSheet(context),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: SizedBox(
                                height: 48,
                                child: OutlinedButton.icon(
                                  onPressed: () => showJoinTripSheet(context),
                                  icon: Icon(Icons.group_add_rounded, size: 20, color: p.brand),
                                  label: const Text('Join trip'),
                                  style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (hero != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                        child: _TripGlance(trip: hero, onOpen: () => _openTrip(hero)),
                      ),
                    ),

                  if (restOngoing.isNotEmpty) ..._section('Happening now', restOngoing),
                  if (restUpcoming.isNotEmpty) ..._section('Upcoming', restUpcoming),
                  if (past.isNotEmpty) ..._section('Past trips', past),
                ],

                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _section(String title, List<TripEntity> trips) {
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
          child: SectionHeader(eyebrow: 'Your trips · ${trips.length}', title: title),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverList.separated(
          itemCount: trips.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) => TripCard(trip: trips[i], onTap: () => _openTrip(trips[i]))
              .animate(delay: (40 * i).ms)
              .fadeIn(duration: 250.ms)
              .slideY(begin: 0.08, end: 0),
        ),
      ),
    ];
  }
}

/// "Your travel buddy says…" sticker banner with the suitcase mascot.
class _BuddyBanner extends StatelessWidget {
  final TripEntity trip;
  const _BuddyBanner({required this.trip});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final place = trip.destination.split(',').first.trim();
    final String headline;
    final String sub;
    if (trip.isOngoing) {
      headline = 'Day ${trip.currentDayNumber} in $place!';
      final left = trip.durationDays - trip.currentDayNumber;
      sub = left <= 0 ? 'Last day — make it count.' : '${AppFormatters.plural(left, 'more day')} of fun to go.';
    } else {
      headline = 'Ready, set, $place!';
      final d = trip.daysUntilStart;
      sub = d <= 1 ? 'The fun begins tomorrow. Pack up!' : 'Only $d days until the fun begins.';
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        PlayCard(
          sticker: true,
          radius: 23,
          color: p.tile(AppColors.tileMint),
          padding: const EdgeInsets.fromLTRB(17, 16, 108, 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Eyebrow('Your travel buddy says', color: p.isDark ? AppColors.mint : const Color(0xFF4F876F)),
                const SizedBox(height: 4),
                Text(
                  headline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headlineMedium.copyWith(color: p.textPrimary, height: 1.1),
                ),
                const SizedBox(height: 4),
                Text(sub, style: AppTypography.caption.copyWith(color: p.textSecondary)),
              ],
            ),
          ),
        ),
        Positioned(
          right: 88,
          top: -9,
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.sun,
              shape: BoxShape.circle,
              border: Border.all(color: p.ink, width: 2),
            ),
          ),
        ),
        const Positioned(
          right: 12,
          top: 6,
          child: Text('✦', style: TextStyle(color: Color(0xFFFF6F61), fontSize: 22)),
        ),
        const Positioned(right: 16, bottom: -6, child: SuitcaseBuddy(size: 86)),
      ],
    );
  }
}

/// Stats for the highlighted trip: spend, your balance and packing.
class _TripGlance extends ConsumerWidget {
  final TripEntity trip;
  final VoidCallback onOpen;
  const _TripGlance({required this.trip, required this.onOpen});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final uid = ref.watch(currentUserIdProvider);
    final expenses = ref.watch(expensesProvider(trip.id)).valueOrNull;
    final packing = ref.watch(packingProvider(trip.id)).valueOrNull;

    final spending = (expenses ?? const []).where((e) => !e.isSettlement).toList();
    final total = spending.fold<double>(0, (s, e) => s + e.amount);
    final net = (expenses ?? const []).fold<double>(0, (s, e) => s + e.netFor(uid));
    final packed = (packing ?? const []).where((i) => i.isPacked).length;
    final items = packing?.length ?? 0;

    final String balance;
    final String balanceSub;
    if (expenses == null) {
      balance = '…';
      balanceSub = 'loading';
    } else if (net > 0.009) {
      balance = '+${AppFormatters.currency(net)}';
      balanceSub = "you're owed";
    } else if (net < -0.009) {
      balance = AppFormatters.currency(-net);
      balanceSub = 'you owe';
    } else {
      balance = AppFormatters.currency(0);
      balanceSub = 'all square';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          eyebrow: 'Quick glance',
          title: 'Trip at a glance',
          sparkle: true,
          actionLabel: 'View trip',
          onAction: onOpen,
        ),
        const SizedBox(height: 14),
        PlayCard(
          onTap: onOpen,
          color: p.tile(AppColors.tileLavender),
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
          child: Row(
            children: [
              const IconBox(
                icon: Icons.account_balance_wallet_rounded,
                color: Color(0xFF5A4311),
                background: Color(0xFFFFDB70),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total trip expenses', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                    Text(
                      expenses == null ? '…' : AppFormatters.currency(total),
                      style: AppTypography.amountMedium.copyWith(color: p.textPrimary),
                    ),
                    Text(
                      AppFormatters.plural(spending.length, 'expense'),
                      style: AppTypography.caption.copyWith(color: p.textTertiary, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.textTertiary),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _StatTile(
                  color: p.tile(AppColors.tileMint),
                  icon: Icons.swap_horiz_rounded,
                  iconColor: AppColors.success,
                  label: 'Your balance',
                  value: balance,
                  sub: balanceSub,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  color: p.tile(AppColors.tilePeach),
                  icon: Icons.check_rounded,
                  iconColor: AppColors.coralDark,
                  label: 'Ready to pack',
                  value: packing == null ? '…' : (items == 0 ? '—' : '${(packed * 100 / items).round()}%'),
                  sub: items == 0 ? 'no list yet' : '$packed of $items items',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final Color color;
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String sub;

  const _StatTile({
    required this.color,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PlayCard(
      color: color,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBox(icon: icon, color: iconColor, size: 34),
          const SizedBox(height: 12),
          Text(label, style: AppTypography.caption.copyWith(color: p.textSecondary)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppTypography.amountMedium.copyWith(color: p.textPrimary)),
          ),
          Text(sub, style: AppTypography.caption.copyWith(color: p.textTertiary, fontSize: 10.5)),
        ],
      ),
    );
  }
}

class _DemoBanner extends StatelessWidget {
  final VoidCallback onExit;
  const _DemoBanner({required this.onExit});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PlayCard(
      color: p.tile(AppColors.tileButter),
      shadowDepth: 3,
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      child: Row(
        children: [
          const Icon(Icons.science_outlined, color: AppColors.warning, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Demo mode — sample data, nothing is saved or shared.',
              style: AppTypography.bodySmall.copyWith(color: p.textPrimary),
            ),
          ),
          TextButton(onPressed: onExit, child: const Text('Exit')),
        ],
      ),
    );
  }
}

class _EmptyTrips extends StatelessWidget {
  final VoidCallback onCreate;
  final VoidCallback onJoin;
  const _EmptyTrips({required this.onCreate, required this.onJoin});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SuitcaseBuddy(size: 120)
              .animate()
              .scale(begin: const Offset(0.8, 0.8), duration: 400.ms, curve: Curves.easeOutBack),
          const SizedBox(height: 22),
          Text(
            'No trips yet',
            style: AppTypography.headlineLarge.copyWith(color: p.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            'Plan a new trip and invite your friends,\nor join one with a code from a friend.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyMedium.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: 28),
          GradientButton(text: 'Plan a trip', icon: Icons.add_rounded, onPressed: onCreate),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: onJoin,
              icon: Icon(Icons.group_add_rounded, color: p.brand),
              label: const Text('I have an invite code'),
            ),
          ),
        ],
      ),
    );
  }
}
