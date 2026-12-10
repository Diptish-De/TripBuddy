import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/async_content.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../domain/poll_entity.dart';
import '../providers/voting_provider.dart';

class PollsView extends ConsumerWidget {
  final TripEntity trip;
  const PollsView({super.key, required this.trip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(votingProvider(trip.id));
    final notifier = ref.read(votingProvider(trip.id).notifier);
    final uid = ref.watch(currentUserIdProvider);

    return AsyncContent<List<PollEntity>>(
      value: async,
      onRetry: notifier.refresh,
      builder: (polls) {
        Future<void> onRefresh() => pullRefresh(context, () => notifier.refresh(throwOnError: true));

        if (polls.isEmpty) {
          return RefreshIndicator(
            onRefresh: onRefresh,
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: EmptyState(
                    icon: Icons.how_to_vote_outlined,
                    title: 'No polls yet',
                    subtitle: 'Can\'t agree on dinner or the day-3 plan? Put it to a vote.',
                    actionLabel: 'Start a poll',
                    onAction: () => showCreatePollSheet(context, trip),
                    color: AppColors.info,
                  ),
                ),
              ),
            ),
          );
        }

        final active = polls.where((p) => p.isActive).toList();
        final closed = polls.where((p) => !p.isActive).toList();

        return RefreshIndicator(
          onRefresh: onRefresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            children: [
              for (final poll in active) _PollCard(trip: trip, poll: poll, uid: uid),
              if (closed.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
                  child: Text(
                    'CLOSED',
                    style: AppTypography.overline.copyWith(color: context.palette.textTertiary),
                  ),
                ),
                for (final poll in closed) _PollCard(trip: trip, poll: poll, uid: uid),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _PollCard extends ConsumerWidget {
  final TripEntity trip;
  final PollEntity poll;
  final String uid;

  const _PollCard({required this.trip, required this.poll, required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final notifier = ref.read(votingProvider(trip.id).notifier);
    final canManage = poll.createdBy == uid || trip.isAdmin(uid);
    final total = poll.totalVotes;
    final maxVotes = poll.options.fold<int>(0, (m, o) => o.votes.length > m ? o.votes.length : m);
    final by = poll.createdBy == uid ? 'You' : AppFormatters.firstName(poll.createdByName);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(poll.question, style: AppTypography.headlineSmall.copyWith(color: p.textPrimary)),
                      const SizedBox(height: 4),
                      Text(
                        [
                          '$by asked',
                          AppFormatters.plural(poll.voterCount, 'vote'),
                          if (poll.allowMultiple) 'pick any',
                        ].join(' · '),
                        style: AppTypography.caption.copyWith(color: p.textTertiary),
                      ),
                    ],
                  ),
                ),
                if (!poll.isActive)
                  Container(
                    margin: const EdgeInsets.only(top: 2, right: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('Closed', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                  ),
                if (canManage)
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert_rounded, color: p.textTertiary, size: 20),
                    onSelected: (value) async {
                      if (value == 'toggle') {
                        await runGuarded(
                          context,
                          () => notifier.setActive(poll.id, !poll.isActive),
                          success: poll.isActive ? 'Poll closed' : 'Poll reopened',
                        );
                      } else if (value == 'delete') {
                        final ok = await confirmAction(
                          context,
                          title: 'Delete poll?',
                          message: 'The poll and all its votes will be removed.',
                          confirmLabel: 'Delete',
                          destructive: true,
                        );
                        if (ok && context.mounted) {
                          await runGuarded(context, () => notifier.deletePoll(poll.id), success: 'Poll deleted');
                        }
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'toggle',
                        child: Text(poll.isActive ? 'Close voting' : 'Reopen voting'),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete poll', style: TextStyle(color: AppColors.error)),
                      ),
                    ],
                  )
                else
                  const SizedBox(width: 8),
              ],
            ),
            const SizedBox(height: 12),
            for (final option in poll.options)
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 8),
                child: _OptionBar(
                  option: option,
                  total: total,
                  mine: option.hasVoted(uid),
                  leading: total > 0 && option.votes.length == maxVotes,
                  enabled: poll.isActive,
                  multi: poll.allowMultiple,
                  onTap: () => runGuarded(context, () => notifier.vote(poll.id, option.id)),
                ),
              ),
            if (poll.isActive && !poll.hasVoted(uid))
              Padding(
                padding: const EdgeInsets.only(left: 2, top: 2),
                child: Text(
                  poll.allowMultiple ? 'Tap all that work for you' : 'Tap an option to vote',
                  style: AppTypography.caption.copyWith(color: AppColors.primaryPurple),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OptionBar extends StatelessWidget {
  final PollOptionEntity option;
  final int total;
  final bool mine;
  final bool leading;
  final bool enabled;
  final bool multi;
  final VoidCallback onTap;

  const _OptionBar({
    required this.option,
    required this.total,
    required this.mine,
    required this.leading,
    required this.enabled,
    required this.multi,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fraction = option.votePercentage(total);
    final barColor = mine ? AppColors.primaryPurple : (leading ? AppColors.primaryCyan : p.textTertiary);

    return Material(
      color: p.surfaceAlt,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Stack(
          children: [
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: AnimatedFractionallySizedBox(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  widthFactor: fraction.clamp(0.0, 1.0),
                  heightFactor: 1,
                  child: Container(color: barColor.withValues(alpha: p.isDark ? 0.28 : 0.16)),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: mine ? AppColors.primaryPurple : Colors.transparent, width: 1.4),
              ),
              child: Row(
                children: [
                  Icon(
                    mine
                        ? (multi ? Icons.check_box_rounded : Icons.radio_button_checked_rounded)
                        : (multi ? Icons.check_box_outline_blank_rounded : Icons.radio_button_unchecked_rounded),
                    size: 20,
                    color: mine ? AppColors.primaryPurple : p.textTertiary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      option.optionText,
                      style: AppTypography.bodyMedium.copyWith(
                        color: p.textPrimary,
                        fontWeight: mine || leading ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (option.votes.isNotEmpty) ...[
                    AvatarStack(
                      people: [for (final v in option.votes) AvatarInfo(id: v.userId, name: v.userName)],
                      size: 20,
                      maxVisible: 3,
                      ringColor: p.surfaceAlt,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    total == 0 ? '0' : '${(fraction * 100).round()}%',
                    style: AppTypography.labelMedium.copyWith(color: p.textSecondary, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Create poll ──────────────────────────────────────────────────────────────

Future<void> showCreatePollSheet(BuildContext context, TripEntity trip) {
  return showAppSheet(
    context,
    title: 'New poll',
    subtitle: 'Everyone in the trip can vote.',
    builder: (_) => _CreatePollForm(trip: trip),
  );
}

class _CreatePollForm extends ConsumerStatefulWidget {
  final TripEntity trip;
  const _CreatePollForm({required this.trip});

  @override
  ConsumerState<_CreatePollForm> createState() => _CreatePollFormState();
}

class _CreatePollFormState extends ConsumerState<_CreatePollForm> {
  static const _maxOptions = 10;
  final _formKey = GlobalKey<FormState>();
  final _question = TextEditingController();
  final List<TextEditingController> _options = [TextEditingController(), TextEditingController()];
  bool _multiple = false;
  bool _saving = false;

  @override
  void dispose() {
    _question.dispose();
    for (final c in _options) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final options = _options.map((c) => c.text.trim()).where((t) => t.isNotEmpty).toList();
    final unique = options.map((o) => o.toLowerCase()).toSet();
    if (options.length < 2) {
      showSnack(context, 'Add at least two options', error: true);
      return;
    }
    if (unique.length != options.length) {
      showSnack(context, 'Two options are the same', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(votingProvider(widget.trip.id).notifier).createPoll(
            question: _question.text.trim(),
            options: options,
            allowMultiple: _multiple,
          );
      if (mounted) {
        Navigator.pop(context);
        showSnack(context, 'Poll created');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, friendlyError(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _question,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Ask a question' : null,
            decoration: const InputDecoration(
              labelText: 'Question',
              hintText: 'e.g. Where should we have dinner tonight?',
            ),
          ),
          const SizedBox(height: 16),
          const FieldLabel('Options'),
          for (var i = 0; i < _options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TextFormField(
                key: ObjectKey(_options[i]),
                controller: _options[i],
                textCapitalization: TextCapitalization.sentences,
                textInputAction: i == _options.length - 1 ? TextInputAction.done : TextInputAction.next,
                decoration: InputDecoration(
                  hintText: 'Option ${i + 1}',
                  prefixIcon: Icon(Icons.radio_button_unchecked_rounded, size: 20, color: p.textTertiary),
                  suffixIcon: _options.length > 2
                      ? IconButton(
                          tooltip: 'Remove option',
                          icon: Icon(Icons.close_rounded, size: 18, color: p.textTertiary),
                          onPressed: () {
                            final removed = _options[i];
                            setState(() => _options.removeAt(i));
                            WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
                          },
                        )
                      : null,
                ),
              ),
            ),
          if (_options.length < _maxOptions)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _options.add(TextEditingController())),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add option'),
              ),
            ),
          const SizedBox(height: 4),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _multiple,
            onChanged: (v) => setState(() => _multiple = v),
            title: Text('Allow multiple choices', style: AppTypography.labelLarge.copyWith(color: p.textPrimary)),
            subtitle: Text(
              'People can pick more than one option',
              style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
            ),
          ),
          const SizedBox(height: 16),
          GradientButton(
            text: 'Create poll',
            icon: Icons.how_to_vote_rounded,
            isLoading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
