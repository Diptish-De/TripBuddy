import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/widgets/profile_sheet.dart';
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
      body: SafeArea(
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
                  padding: const EdgeInsets.fromLTRB(20, 16, 16, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _greeting(),
                              style: AppTypography.bodyMedium.copyWith(color: p.textSecondary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${AppFormatters.firstName(user?.displayName ?? 'Traveler')} 👋',
                              style: AppTypography.headlineLarge.copyWith(
                                color: p.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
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
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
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
                if (hero != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                      child: NextTripHero(trip: hero, onTap: () => _openTrip(hero)),
                    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.06, end: 0),
                  ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: GradientButton(
                            text: 'New trip',
                            icon: Icons.add_rounded,
                            height: 50,
                            onPressed: () => showTripFormSheet(context),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 50,
                            child: OutlinedButton.icon(
                              onPressed: () => showJoinTripSheet(context),
                              icon: Icon(Icons.group_add_rounded, size: 20, color: p.brand),
                              label: const Text('Join trip'),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.zero,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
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
    );
  }

  List<Widget> _section(String title, List<TripEntity> trips) {
    final p = context.palette;
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 20, 10),
          child: Row(
            children: [
              Text(title, style: AppTypography.headlineSmall.copyWith(color: p.textPrimary)),
              const SizedBox(width: 8),
              Text('${trips.length}', style: AppTypography.labelMedium.copyWith(color: p.textTertiary)),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverList.separated(
          itemCount: trips.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => TripCard(trip: trips[i], onTap: () => _openTrip(trips[i]))
              .animate(delay: (40 * i).ms)
              .fadeIn(duration: 250.ms)
              .slideY(begin: 0.08, end: 0),
        ),
      ),
    ];
  }
}

class _DemoBanner extends StatelessWidget {
  final VoidCallback onExit;
  const _DemoBanner({required this.onExit});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: p.isDark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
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
          Container(
            width: 120,
            height: 120,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.primaryGradient),
            child: const Icon(Icons.luggage_rounded, size: 56, color: Colors.white),
          ).animate().scale(begin: const Offset(0.8, 0.8), duration: 400.ms, curve: Curves.easeOutBack),
          const SizedBox(height: 26),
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
            height: 54,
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
