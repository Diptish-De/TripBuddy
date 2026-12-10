import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/trip_entity.dart';
import '../providers/trip_provider.dart';
import 'trip_sheets.dart';

Future<void> showMembersSheet(BuildContext context, TripEntity trip) {
  return showAppSheet(
    context,
    title: 'Trip crew',
    subtitle: '${AppFormatters.plural(trip.members.length, 'member')} · ${trip.destination}',
    builder: (_) => _MembersBody(tripId: trip.id),
  );
}

class _MembersBody extends ConsumerWidget {
  final String tripId;
  const _MembersBody({required this.tripId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final trip = ref.watch(tripByIdProvider(tripId));
    final uid = ref.watch(currentUserIdProvider);
    if (trip == null) return const SizedBox.shrink();
    final iAmAdmin = trip.isAdmin(uid);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Invite row
        Material(
          color: AppColors.primaryPurple.withValues(alpha: p.isDark ? 0.14 : 0.07),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => showInviteSheet(context, trip),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.primaryGradient),
                    child: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Invite friends', style: AppTypography.labelLarge.copyWith(color: p.textPrimary)),
                        Text(
                          'Code ${trip.inviteCode}',
                          style: AppTypography.bodySmall.copyWith(color: p.textSecondary, letterSpacing: 1),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: p.textTertiary),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final m in trip.members)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: UserAvatar(name: m.displayName, seed: m.userId, size: 42),
            title: Row(
              children: [
                Flexible(
                  child: Text(
                    m.displayName,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelLarge.copyWith(color: p.textPrimary),
                  ),
                ),
                if (m.userId == uid) ...[
                  const SizedBox(width: 6),
                  Text('(you)', style: AppTypography.bodySmall.copyWith(color: p.textTertiary)),
                ],
              ],
            ),
            subtitle: Text(
              'Joined ${AppFormatters.dateShort(m.joinedAt)}',
              style: AppTypography.caption.copyWith(color: p.textTertiary),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (m.userId == trip.createdBy)
                  _Badge(label: 'Organizer', color: AppColors.warning)
                else if (m.isAdmin)
                  _Badge(label: 'Admin', color: AppColors.info),
                if (iAmAdmin && m.userId != uid && m.userId != trip.createdBy)
                  IconButton(
                    tooltip: 'Remove from trip',
                    icon: Icon(Icons.person_remove_outlined, color: p.textTertiary, size: 20),
                    onPressed: () async {
                      final ok = await confirmAction(
                        context,
                        title: 'Remove ${m.displayName}?',
                        message: 'They will lose access to this trip. Their expenses stay in the history.',
                        confirmLabel: 'Remove',
                        destructive: true,
                      );
                      if (ok && context.mounted) {
                        await runGuarded(
                          context,
                          () => ref.read(tripsProvider.notifier).removeMember(trip.id, m.userId),
                          success: '${AppFormatters.firstName(m.displayName)} removed',
                        );
                      }
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
