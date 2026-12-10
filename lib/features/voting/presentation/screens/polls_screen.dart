import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/tb.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../notes/domain/note_entity.dart';
import '../../../notes/presentation/providers/notes_provider.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../domain/poll_entity.dart';
import '../providers/voting_provider.dart';

const _butter = Color(0xFFFFF5CA);
const _mint = Color(0xFFE4F7EF);
const _mintBorder = Color(0xFF49B894);

enum _Segment { polls, notes }

/// Group polls and shared notes of a trip, behind a Polls / Notes switch.
class PollsScreen extends ConsumerStatefulWidget {
  const PollsScreen({super.key, required this.tripId, this.showNotes = false});
  final String tripId;

  /// Open on the Notes segment instead of Polls.
  final bool showNotes;

  @override
  ConsumerState<PollsScreen> createState() => _PollsScreenState();
}

class _PollsScreenState extends ConsumerState<PollsScreen> {
  late _Segment _segment = widget.showNotes ? _Segment.notes : _Segment.polls;

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(tripByIdProvider(widget.tripId));
    if (trip == null) {
      final loading = ref.watch(tripsProvider.select((s) => s.isLoading && !s.hasValue));
      return _MissingTrip(title: widget.showNotes ? 'Trip notes' : 'Group polls', loading: loading);
    }
    final polls = _segment == _Segment.polls;

    return Scaffold(
      backgroundColor: TB.bg,
      appBar: TbSubHeader(
        title: polls ? 'Group polls' : 'Trip notes',
        subtitle: polls ? 'Decide together · ${trip.name}' : 'Shared with the crew · ${trip.name}',
        action: TbPrimaryIconButton(
          tooltip: polls ? 'New poll' : 'New note',
          onTap: () => polls ? showCreatePollSheet(context, trip) : showNoteSheet(context, trip: trip),
        ),
      ),
      body: TbDotted(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: TbScopeSwitch<_Segment>(
                options: const [
                  (_Segment.polls, 'Polls', 'vote'),
                  (_Segment.notes, 'Notes', 'note'),
                ],
                selected: _segment,
                onChanged: (s) => setState(() => _segment = s),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: polls ? 0 : 1,
                children: [
                  _PollsList(trip: trip),
                  _NotesList(trip: trip),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Polls ─────────────────────────────

class _PollsList extends ConsumerWidget {
  final TripEntity trip;
  const _PollsList({required this.trip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(votingProvider(trip.id));
    final notifier = ref.read(votingProvider(trip.id).notifier);
    final uid = ref.watch(currentUserIdProvider);

    if (!async.hasValue) {
      if (async.hasError) {
        return _StateView(
          icon: 'close',
          tone: TbTone.coral,
          title: "Couldn't load polls",
          body: friendlyError(async.error!),
          action: 'Try again',
          onAction: () => notifier.refresh(),
        );
      }
      return const Center(child: CircularProgressIndicator(color: TB.blue));
    }

    final polls = async.requireValue;
    Future<void> onRefresh() => pullRefresh(context, () => notifier.refresh(throwOnError: true));

    if (polls.isEmpty) {
      return _RefreshableEmpty(
        onRefresh: onRefresh,
        child: _StateView(
          icon: 'vote',
          tone: TbTone.amber,
          title: 'No polls yet',
          body: "Can't agree on dinner or the day-3 plan? Put it to a vote.",
          action: 'Start a poll',
          actionIcon: 'plus',
          onAction: () => showCreatePollSheet(context, trip),
        ),
      );
    }

    final active = polls.where((p) => p.isActive).toList();
    final closed = polls.where((p) => !p.isActive).toList();

    return RefreshIndicator(
      color: TB.blue,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
        children: [
          for (var i = 0; i < active.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _PollCard(trip: trip, poll: active[i], uid: uid, highlight: i == 0),
            ),
          if (closed.isNotEmpty) ...[
            const TbDateLabel('Closed'),
            for (final poll in closed)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _PollCard(trip: trip, poll: poll, uid: uid, highlight: false),
              ),
          ],
        ],
      ),
    );
  }
}

class _PollCard extends ConsumerStatefulWidget {
  final TripEntity trip;
  final PollEntity poll;
  final String uid;
  final bool highlight;

  const _PollCard({required this.trip, required this.poll, required this.uid, required this.highlight});

  @override
  ConsumerState<_PollCard> createState() => _PollCardState();
}

class _PollCardState extends ConsumerState<_PollCard> {
  /// Closed polls start collapsed to their result; tap to see every option.
  bool _expanded = false;

  Future<void> _onMenu(String value) async {
    final poll = widget.poll;
    final notifier = ref.read(votingProvider(widget.trip.id).notifier);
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
      if (ok && mounted) {
        await runGuarded(context, () => notifier.deletePoll(poll.id), success: 'Poll deleted');
      }
    }
  }

  String _topRight(PollEntity poll) {
    if (!poll.isActive) return 'Asked ${AppFormatters.dateShort(poll.createdAt)}';
    final ends = poll.endsAt;
    if (ends != null && ends.isAfter(DateTime.now())) {
      final day = AppFormatters.relativeDay(ends);
      return 'Closes ${day == 'Today' || day == 'Tomorrow' ? day.toLowerCase() : day}';
    }
    return AppFormatters.timeAgo(poll.createdAt);
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final poll = widget.poll;
    final uid = widget.uid;
    final notifier = ref.read(votingProvider(trip.id).notifier);

    final closed = !poll.isActive;
    final canManage = poll.createdBy == uid || trip.isAdmin(uid);
    final total = poll.totalVotes;
    final maxVotes = poll.options.fold<int>(0, (m, o) => o.votes.length > m ? o.votes.length : m);
    final leaders = total == 0 ? const <PollOptionEntity>[] : poll.options.where((o) => o.votes.length == maxVotes).toList();
    final memberCount = trip.members.length;
    final voters = <String, String>{
      for (final o in poll.options)
        for (final v in o.votes) v.userId: v.userName,
    };
    final cardColor = widget.highlight ? _butter : Colors.white;
    final showOptions = !closed || _expanded;

    final by = poll.createdBy == uid ? 'you' : AppFormatters.firstName(poll.createdByName);
    final turnout = memberCount > 0 && poll.voterCount <= memberCount
        ? '${poll.voterCount} of $memberCount voted'
        : AppFormatters.plural(poll.voterCount, 'vote');

    final String meta;
    if (closed && !_expanded) {
      if (total == 0) {
        meta = 'Closed with no votes';
      } else if (leaders.length > 1) {
        meta = 'Tied · ${AppFormatters.plural(maxVotes, 'vote')} each';
      } else {
        meta = 'Winner: ${leaders.first.optionText} · ${AppFormatters.plural(maxVotes, 'vote')}';
      }
    } else {
      meta = ['Created by $by', turnout, if (poll.allowMultiple) 'pick any'].join(' · ');
    }

    final String footer;
    if (total == 0) {
      footer = 'No votes yet';
    } else if (leaders.length > 1) {
      footer = "It's a tie";
    } else {
      footer = closed ? 'Winner: ${leaders.first.optionText}' : '${leaders.first.optionText} is leading';
    }

    final card = TbCard(
      color: cardColor,
      radius: 17,
      padding: const EdgeInsets.fromLTRB(17, 12, 6, 17),
      onTap: closed ? () => setState(() => _expanded = !_expanded) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              closed ? const TbPill.neutral('Closed') : const TbPill.blue('Open'),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _topRight(poll),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TB.t(11, color: TB.muted),
                ),
              ),
              if (canManage)
                PopupMenuButton<String>(
                  tooltip: 'Poll options',
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  onSelected: _onMenu,
                  itemBuilder: (_) => [
                    _menuItem('toggle', closed ? 'vote' : 'check', closed ? 'Reopen voting' : 'Close voting'),
                    _menuItem('delete', 'trash', 'Delete poll', danger: true),
                  ],
                  child: const SizedBox(
                    width: 38,
                    height: 32,
                    child: Center(child: TbIcon('more', size: 20, color: TB.faint)),
                  ),
                )
              else
                const SizedBox(width: 11, height: 32),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(poll.question, style: TB.h(19)),
                const SizedBox(height: 5),
                Text(meta, style: TB.t(12, color: closed && !_expanded ? TB.navy : TB.muted, weight: closed && !_expanded ? FontWeight.w700 : FontWeight.w500)),
                if (showOptions) ...[
                  const SizedBox(height: 7),
                  for (final option in poll.options)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: _OptionTile(
                        option: option,
                        total: total,
                        mine: option.hasVoted(uid),
                        multi: poll.allowMultiple,
                        enabled: poll.isActive,
                        onTap: () => runGuarded(context, () => notifier.vote(poll.id, option.id)),
                      ),
                    ),
                  if (poll.isActive && !poll.hasVoted(uid))
                    Padding(
                      padding: const EdgeInsets.only(top: 11),
                      child: Text(
                        poll.allowMultiple ? 'Tap all that work for you' : 'Tap an option to vote',
                        style: TB.t(12, color: TB.blue, weight: FontWeight.w600),
                      ),
                    ),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      if (voters.isNotEmpty) ...[
                        AvatarStack(
                          people: [for (final e in voters.entries) AvatarInfo(id: e.key, name: e.value)],
                          size: 27,
                          maxVisible: 4,
                          ringColor: cardColor,
                        ),
                        const SizedBox(width: 9),
                      ],
                      Expanded(child: Text(footer, style: TB.t(12, weight: FontWeight.w700))),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  Text('Tap to see all results', style: TB.t(11.5, color: TB.blue, weight: FontWeight.w600)),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    return closed ? Opacity(opacity: 0.72, child: card) : card;
  }
}

class _OptionTile extends StatelessWidget {
  final PollOptionEntity option;
  final int total;
  final bool mine;
  final bool multi;
  final bool enabled;
  final VoidCallback onTap;

  const _OptionTile({
    required this.option,
    required this.total,
    required this.mine,
    required this.multi,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fraction = option.votePercentage(total);
    final count = option.votes.length;
    final bg = mine ? _mint : Colors.white;
    final radius = BorderRadius.circular(12);

    return Semantics(
      button: enabled,
      selected: mine,
      label: '${option.optionText}, ${AppFormatters.plural(count, 'vote')}',
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: mine ? _mintBorder : const Color(0x3339364D), width: 1.5),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Row(
              children: [
                _Radio(selected: mine, multi: multi),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(option.optionText, style: TB.t(13, weight: FontWeight.w700)),
                      const SizedBox(height: 7),
                      TbProgress(value: fraction, height: 3, background: const Color(0xFFEDF0F5)),
                    ],
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: 8),
                  AvatarStack(
                    people: [for (final v in option.votes) AvatarInfo(id: v.userId, name: v.userName)],
                    size: 20,
                    maxVisible: 3,
                    ringColor: bg,
                  ),
                ],
                const SizedBox(width: 10),
                Text('$count', style: TB.t(13, weight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  final bool selected;
  final bool multi;
  const _Radio({required this.selected, required this.multi});

  @override
  Widget build(BuildContext context) {
    final border = selected ? _mintBorder : const Color(0xFFC3CAD7);
    if (multi) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 19,
        height: 19,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? _mintBorder : Colors.white,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: border, width: 1.3),
        ),
        child: selected ? const TbIcon('check', size: 13, color: Colors.white) : null,
      );
    }
    return Container(
      width: 19,
      height: 19,
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: 1.3),
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? _mintBorder : Colors.transparent,
        ),
      ),
    );
  }
}

// ───────────────────────────── Notes ─────────────────────────────

class _NotesList extends ConsumerWidget {
  final TripEntity trip;
  const _NotesList({required this.trip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(notesProvider(trip.id));
    final notifier = ref.read(notesProvider(trip.id).notifier);
    final uid = ref.watch(currentUserIdProvider);

    if (!async.hasValue) {
      if (async.hasError) {
        return _StateView(
          icon: 'close',
          tone: TbTone.coral,
          title: "Couldn't load notes",
          body: friendlyError(async.error!),
          action: 'Try again',
          onAction: () => notifier.refresh(),
        );
      }
      return const Center(child: CircularProgressIndicator(color: TB.blue));
    }

    final notes = async.requireValue;
    Future<void> onRefresh() => pullRefresh(context, () => notifier.refresh(throwOnError: true));

    if (notes.isEmpty) {
      return _RefreshableEmpty(
        onRefresh: onRefresh,
        child: _StateView(
          icon: 'note',
          tone: TbTone.yellow,
          title: 'No notes yet',
          body: 'Hotel addresses, booking refs, Wi-Fi passwords — keep them where everyone can find them.',
          action: 'Write a note',
          actionIcon: 'edit',
          onAction: () => showNoteSheet(context, trip: trip),
        ),
      );
    }

    return RefreshIndicator(
      color: TB.blue,
      onRefresh: onRefresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
        itemCount: notes.length,
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _NoteCard(trip: trip, note: notes[i], uid: uid),
        ),
      ),
    );
  }
}

class _NoteCard extends ConsumerWidget {
  final TripEntity trip;
  final NoteEntity note;
  final String uid;

  const _NoteCard({required this.trip, required this.note, required this.uid});

  Future<void> _onMenu(BuildContext context, WidgetRef ref, String value) async {
    final notifier = ref.read(notesProvider(trip.id).notifier);
    switch (value) {
      case 'pin':
        await runGuarded(context, () => notifier.togglePin(note.id));
      case 'edit':
        await showNoteSheet(context, trip: trip, existing: note);
      case 'copy':
        await copyToClipboard(
          context,
          note.content.isEmpty ? note.title : '${note.title}\n\n${note.content}',
          label: 'Note',
        );
      case 'delete':
        final ok = await confirmAction(
          context,
          title: 'Delete note?',
          message: '"${note.title}" will be removed for everyone.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (ok && context.mounted) {
          await runGuarded(context, () => notifier.deleteNote(note.id), success: 'Note deleted');
        }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final author = note.addedBy == uid ? 'You' : AppFormatters.firstName(note.addedByName);
    final edited = note.updatedAt.difference(note.createdAt).inMinutes >= 1;
    final meta =
        '$author · ${AppFormatters.timeAgo(edited ? note.updatedAt : note.createdAt)}${edited ? ' (edited)' : ''}';
    final content = note.content.trim();

    return TbCard(
      color: note.isPinned ? _butter : Colors.white,
      radius: 16,
      padding: const EdgeInsets.fromLTRB(15, 13, 4, 15),
      onTap: () => showNoteSheet(context, trip: trip, existing: note),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TbIconBox('note', tone: note.isPinned ? TbTone.yellow : TbTone.violet, size: 36),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(note.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TB.h(16)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (note.isPinned) const TbPill.sun('Pinned'),
                        Text(meta, style: TB.t(11.5, color: TB.faint)),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Note options',
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                onSelected: (v) => _onMenu(context, ref, v),
                itemBuilder: (_) => [
                  _menuItem('pin', 'pin', note.isPinned ? 'Unpin' : 'Pin to top'),
                  _menuItem('edit', 'edit', 'Edit'),
                  _menuItem('copy', 'copy', 'Copy text'),
                  _menuItem('delete', 'trash', 'Delete', danger: true),
                ],
                child: const SizedBox(
                  width: 38,
                  height: 32,
                  child: Center(child: TbIcon('more', size: 20, color: TB.faint)),
                ),
              ),
            ],
          ),
          if (content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 11, 11, 0),
              child: Text(
                content,
                maxLines: 8,
                overflow: TextOverflow.ellipsis,
                style: TB.t(13.5, color: TB.ink, height: 1.45),
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Create poll sheet ─────────────────────────────

/// Sheet to start a new poll in [trip].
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
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Question'),
          TextFormField(
            controller: _question,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            style: TB.t(14),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Ask a question' : null,
            decoration: const InputDecoration(hintText: 'e.g. Where should we have dinner tonight?'),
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
                style: TB.t(14),
                decoration: InputDecoration(
                  hintText: 'Option ${i + 1}',
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 13, right: 9),
                    child: _multiple
                        ? Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: const Color(0xFFC3CAD7), width: 1.3),
                            ),
                          )
                        : Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFFC3CAD7), width: 1.3),
                            ),
                          ),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                  suffixIcon: _options.length > 2
                      ? IconButton(
                          tooltip: 'Remove option',
                          icon: const TbIcon('close', size: 16, color: TB.faint),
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
              child: InkWell(
                onTap: () => setState(() => _options.add(TextEditingController())),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const TbIcon('plus', size: 18, color: TB.blue),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text('Add option', style: TB.t(13.5, color: TB.blue, weight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 10),
          TbCard(
            shadow: false,
            radius: 14,
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            onTap: () => setState(() => _multiple = !_multiple),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Allow multiple choices', style: TB.t(14, weight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text('People can pick more than one option', style: TB.t(12, color: TB.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Switch.adaptive(
                  value: _multiple,
                  activeTrackColor: TB.blue,
                  onChanged: (v) => setState(() => _multiple = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TbPrimaryButton(label: 'Create poll', icon: 'vote', loading: _saving, onPressed: _save),
        ],
      ),
    );
  }
}

// ───────────────────────────── Note sheet ─────────────────────────────

/// Sheet to write a new note, or view/edit [existing].
Future<void> showNoteSheet(BuildContext context, {required TripEntity trip, NoteEntity? existing}) {
  return showAppSheet(
    context,
    title: existing == null ? 'New note' : 'Note',
    builder: (_) => _NoteForm(trip: trip, existing: existing),
  );
}

class _NoteForm extends ConsumerStatefulWidget {
  final TripEntity trip;
  final NoteEntity? existing;
  const _NoteForm({required this.trip, this.existing});

  @override
  ConsumerState<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends ConsumerState<_NoteForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title = TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _content = TextEditingController(text: widget.existing?.content ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final existing = widget.existing;
    final title = _title.text.trim();
    final content = _content.text.trim();
    if (existing != null && existing.title == title && existing.content == content) {
      Navigator.pop(context);
      return;
    }
    setState(() => _saving = true);
    final notifier = ref.read(notesProvider(widget.trip.id).notifier);
    try {
      if (existing == null) {
        await notifier.addNote(title: title, content: content);
      } else {
        await notifier.updateNote(existing.id, title: title, content: content);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, friendlyError(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Title'),
          TextFormField(
            controller: _title,
            autofocus: existing == null,
            textCapitalization: TextCapitalization.sentences,
            style: TB.t(14, weight: FontWeight.w600),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Give it a title' : null,
            decoration: const InputDecoration(hintText: 'e.g. Hotel details'),
          ),
          const SizedBox(height: 14),
          const FieldLabel('Details'),
          TextFormField(
            controller: _content,
            textCapitalization: TextCapitalization.sentences,
            keyboardType: TextInputType.multiline,
            minLines: 5,
            maxLines: 14,
            style: TB.t(14, height: 1.45),
            decoration: const InputDecoration(
              hintText: 'Address, check-in time, booking ID, phone numbers…',
              alignLabelWithHint: true,
            ),
          ),
          if (existing != null) ...[
            const SizedBox(height: 10),
            Text(
              'Added by ${existing.addedByName} · ${AppFormatters.dateWithDay(existing.createdAt)}',
              style: TB.t(12, color: TB.faint),
            ),
          ],
          const SizedBox(height: 20),
          TbPrimaryButton(
            label: existing == null ? 'Save note' : 'Save changes',
            icon: 'check',
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Shared bits ─────────────────────────────

PopupMenuItem<String> _menuItem(String value, String icon, String label, {bool danger = false}) {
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

class _RefreshableEmpty extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final Widget child;
  const _RefreshableEmpty({required this.onRefresh, required this.child});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: TB.blue,
      onRefresh: onRefresh,
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _StateView extends StatelessWidget {
  final String icon;
  final TbTone tone;
  final String title;
  final String body;
  final String? action;
  final String? actionIcon;
  final VoidCallback? onAction;

  const _StateView({
    required this.icon,
    required this.tone,
    required this.title,
    required this.body,
    this.action,
    this.actionIcon,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TbIconBox(icon, tone: tone, size: 62),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: TB.h(20)),
            const SizedBox(height: 6),
            Text(body, textAlign: TextAlign.center, style: TB.t(13.5, color: TB.muted)),
            if (action != null) ...[
              const SizedBox(height: 20),
              SizedBox(width: 240, child: TbPrimaryButton(label: action!, icon: actionIcon, onPressed: onAction)),
            ],
          ],
        ),
      ),
    );
  }
}

class _MissingTrip extends StatelessWidget {
  final String title;
  final bool loading;
  const _MissingTrip({required this.title, required this.loading});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TB.bg,
      appBar: TbSubHeader(title: title, subtitle: loading ? 'Loading…' : 'Not available'),
      body: TbDotted(
        child: Center(
          child: loading
              ? const CircularProgressIndicator(color: TB.blue)
              : Text('Trip not found', style: TB.t(14, color: TB.muted)),
        ),
      ),
    );
  }
}
