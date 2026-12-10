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
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../../voting/presentation/widgets/polls_view.dart';
import '../../domain/note_entity.dart';
import '../providers/notes_provider.dart';

/// Notes and polls share a tab; the dashboard owns which one is showing so its
/// floating button can match.
class NotesTab extends StatelessWidget {
  final TripEntity trip;
  final bool showPolls;
  final ValueChanged<bool> onShowPollsChanged;

  const NotesTab({
    super.key,
    required this.trip,
    required this.showPolls,
    required this.onShowPollsChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.sticky_note_2_outlined),
                    label: Text('Notes'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.how_to_vote_outlined),
                    label: Text('Polls'),
                  ),
                ],
                selected: {showPolls},
                showSelectedIcon: false,
                onSelectionChanged: (s) => onShowPollsChanged(s.first),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: showPolls ? 1 : 0,
              children: [
                _NotesList(trip: trip),
                PollsView(trip: trip),
              ],
            ),
          ),
        ],
    );
  }
}

class _NotesList extends ConsumerWidget {
  final TripEntity trip;
  const _NotesList({required this.trip});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(notesProvider(trip.id));
    final notifier = ref.read(notesProvider(trip.id).notifier);
    final uid = ref.watch(currentUserIdProvider);

    return AsyncContent<List<NoteEntity>>(
      value: async,
      onRetry: notifier.refresh,
      builder: (notes) {
        Future<void> onRefresh() => pullRefresh(context, () => notifier.refresh(throwOnError: true));

        if (notes.isEmpty) {
          return RefreshIndicator(
            onRefresh: onRefresh,
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: EmptyState(
                    icon: Icons.sticky_note_2_outlined,
                    title: 'No notes yet',
                    subtitle: 'Hotel addresses, booking refs, Wi-Fi passwords — keep them where everyone can find them.',
                    actionLabel: 'Write a note',
                    actionIcon: Icons.edit_note_rounded,
                    onAction: () => showNoteSheet(context, trip: trip),
                    color: AppColors.accentOrange,
                  ),
                ),
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: onRefresh,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            itemCount: notes.length,
            itemBuilder: (context, i) => _NoteCard(trip: trip, note: notes[i], uid: uid),
          ),
        );
      },
    );
  }
}

class _NoteCard extends ConsumerWidget {
  final TripEntity trip;
  final NoteEntity note;
  final String uid;

  const _NoteCard({required this.trip, required this.note, required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final notifier = ref.read(notesProvider(trip.id).notifier);
    final author = note.addedBy == uid ? 'You' : AppFormatters.firstName(note.addedByName);
    final edited = note.updatedAt.difference(note.createdAt).inMinutes >= 1;
    final pinColor = AppColors.accentOrange;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: note.isPinned ? pinColor.withValues(alpha: p.isDark ? 0.10 : 0.06) : p.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => showNoteSheet(context, trip: trip, existing: note),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 6, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: note.isPinned ? pinColor.withValues(alpha: 0.4) : p.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (note.isPinned) ...[
                      Icon(Icons.push_pin_rounded, size: 16, color: pinColor),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        note.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headlineSmall.copyWith(color: p.textPrimary),
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert_rounded, size: 20, color: p.textTertiary),
                      onSelected: (value) async {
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
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'pin', child: Text(note.isPinned ? 'Unpin' : 'Pin to top')),
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        const PopupMenuItem(value: 'copy', child: Text('Copy text')),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete', style: TextStyle(color: AppColors.error)),
                        ),
                      ],
                    ),
                  ],
                ),
                if (note.content.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 10, bottom: 8),
                    child: Text(
                      note.content,
                      maxLines: 8,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium.copyWith(color: p.textSecondary, height: 1.45),
                    ),
                  ),
                Text(
                  '$author · ${AppFormatters.timeAgo(edited ? note.updatedAt : note.createdAt)}${edited ? ' (edited)' : ''}',
                  style: AppTypography.caption.copyWith(color: p.textTertiary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Note editor ──────────────────────────────────────────────────────────────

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
          TextFormField(
            controller: _title,
            autofocus: existing == null,
            textCapitalization: TextCapitalization.sentences,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Give it a title' : null,
            decoration: const InputDecoration(labelText: 'Title', hintText: 'e.g. Hotel details'),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _content,
            textCapitalization: TextCapitalization.sentences,
            keyboardType: TextInputType.multiline,
            minLines: 5,
            maxLines: 14,
            decoration: const InputDecoration(
              labelText: 'Details',
              hintText: 'Address, check-in time, booking ID, phone numbers…',
              alignLabelWithHint: true,
            ),
          ),
          if (existing != null) ...[
            const SizedBox(height: 10),
            Text(
              'Added by ${existing.addedByName} · ${AppFormatters.dateWithDay(existing.createdAt)}',
              style: AppTypography.caption.copyWith(color: context.palette.textTertiary),
            ),
          ],
          const SizedBox(height: 20),
          GradientButton(
            text: existing == null ? 'Save note' : 'Save changes',
            icon: Icons.check_rounded,
            isLoading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
