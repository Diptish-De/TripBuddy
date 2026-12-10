import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/tb.dart';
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
    builder: (_) => _MembersBody(tripId: trip.id, opener: context),
  );
}

class _MembersBody extends ConsumerWidget {
  final String tripId;
  final BuildContext opener;
  const _MembersBody({required this.tripId, required this.opener});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripByIdProvider(tripId));
    final me = ref.watch(currentUserProvider);
    final uid = me?.id ?? '';
    if (trip == null) return const SizedBox.shrink();
    final iAmAdmin = trip.isAdmin(uid);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TbCard(
          color: const Color(0xFFEFEAFF),
          radius: 16,
          padding: const EdgeInsets.all(14),
          onTap: () {
            Navigator.of(context).pop();
            if (opener.mounted) showInviteSheet(opener, trip);
          },
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: TB.blue, borderRadius: BorderRadius.circular(12)),
                child: const Center(child: TbIcon('qr', size: 22, color: Colors.white)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Invite friends', style: TB.t(14.5, weight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text('Show the trip QR · code ${trip.inviteCode}', style: TB.t(12, color: TB.muted)),
                  ],
                ),
              ),
              const TbIcon('arrow', size: 20, color: TB.blue),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final m in trip.members)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: TB.border))),
            child: Row(
              children: [
                UserAvatar(name: m.displayName, seed: m.userId, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.userId == uid ? '${m.displayName} (you)' : m.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TB.t(14, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _upiLine(m, uid, me?.hasUpi ?? false),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TB.t(12, color: TB.muted),
                      ),
                    ],
                  ),
                ),
                if (m.userId == trip.createdBy)
                  const TbPill.amber('Organizer')
                else if (m.isAdmin)
                  const TbPill.blue('Admin'),
                if (iAmAdmin && m.userId != uid && m.userId != trip.createdBy)
                  IconButton(
                    tooltip: 'Remove from trip',
                    icon: const TbIcon('trash', size: 19, color: TB.faint),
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

  static String _upiLine(TripMemberEntity m, String uid, bool iHaveUpi) {
    final has = m.userId == uid ? iHaveUpi : (m.user?.hasUpi ?? false);
    final joined = 'Joined ${AppFormatters.dateShort(m.joinedAt)}';
    return has ? '$joined · UPI QR added ✓' : '$joined · no UPI QR yet';
  }
}
