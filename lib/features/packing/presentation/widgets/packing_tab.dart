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
import '../../../../core/widgets/playful.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../domain/packing_item_entity.dart';
import '../providers/packing_provider.dart';

enum _Filter { all, mine, shared }

class PackingTab extends ConsumerStatefulWidget {
  final TripEntity trip;
  const PackingTab({super.key, required this.trip});

  @override
  ConsumerState<PackingTab> createState() => _PackingTabState();
}

class _PackingTabState extends ConsumerState<PackingTab> {
  _Filter _filter = _Filter.all;

  TripEntity get trip => widget.trip;

  Future<void> _remove(PackingItemEntity item) async {
    final notifier = ref.read(packingProvider(trip.id).notifier);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await notifier.removeItem(item.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('Removed "${item.itemName}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => notifier
                .addItems([item.itemName], category: item.category, assignedTo: item.assignedTo)
                .catchError((Object e) {
              if (mounted) showSnack(context, friendlyError(e), error: true);
            }),
          ),
        ));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(packingProvider(trip.id));
    final notifier = ref.read(packingProvider(trip.id).notifier);
    final uid = ref.watch(currentUserIdProvider);

    return AsyncContent<List<PackingItemEntity>>(
        value: async,
        onRetry: notifier.refresh,
        builder: (items) {
          Future<void> onRefresh() => pullRefresh(context, () => notifier.refresh(throwOnError: true));

          if (items.isEmpty) {
            return RefreshIndicator(
              onRefresh: onRefresh,
              child: LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: c.maxHeight),
                    child: EmptyState(
                      icon: Icons.luggage_outlined,
                      title: 'Nothing to pack yet',
                      subtitle: 'Make a shared checklist so nobody forgets the charger (again).',
                      actionLabel: 'Add items',
                      onAction: () => showAddPackingSheet(context, trip),
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ),
            );
          }

          final visible = switch (_filter) {
            _Filter.all => items,
            _Filter.mine => items.where((i) => i.assignedTo == uid).toList(),
            _Filter.shared => items.where((i) => i.assignedTo == null).toList(),
          };

          final byCategory = <String, List<PackingItemEntity>>{};
          for (final item in visible) {
            final cat = PackingCategories.all.contains(item.category) ? item.category : 'other';
            byCategory.putIfAbsent(cat, () => []).add(item);
          }
          final categories = PackingCategories.all.where(byCategory.containsKey).toList();

          return RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              children: [
                _ProgressCard(items: items, uid: uid),
                const SizedBox(height: 14),
                SegmentedButton<_Filter>(
                  segments: [
                    ButtonSegment(value: _Filter.all, label: Text('All (${items.length})')),
                    ButtonSegment(
                      value: _Filter.mine,
                      label: Text('Mine (${items.where((i) => i.assignedTo == uid).length})'),
                    ),
                    ButtonSegment(
                      value: _Filter.shared,
                      label: Text('Group (${items.where((i) => i.assignedTo == null).length})'),
                    ),
                  ],
                  selected: {_filter},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _filter = s.first),
                ),
                const SizedBox(height: 14),
                if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Text(
                      _filter == _Filter.mine
                          ? 'Nothing assigned to you. Tap a person chip on any item to claim it.'
                          : 'Everything here has an owner.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMedium.copyWith(color: context.palette.textSecondary),
                    ),
                  ),
                for (final cat in categories)
                  _CategorySection(
                    trip: trip,
                    category: cat,
                    items: byCategory[cat]!,
                    uid: uid,
                    onRemove: _remove,
                  ),
              ],
            ),
          );
        },
    );
  }
}

class _ProgressCard extends StatelessWidget {
  final List<PackingItemEntity> items;
  final String uid;
  const _ProgressCard({required this.items, required this.uid});

  @override
  Widget build(BuildContext context) {
    final packed = items.where((i) => i.isPacked).length;
    final progress = items.isEmpty ? 0.0 : packed / items.length;
    final mine = items.where((i) => i.assignedTo == uid).toList();
    final minePending = mine.where((i) => !i.isPacked).length;

    final String message;
    if (packed == items.length) {
      message = 'All packed — you\'re ready to go! 🎉';
    } else if (minePending > 0) {
      message = '${AppFormatters.plural(minePending, 'item')} still on you';
    } else if (progress >= 0.5) {
      message = 'More than halfway there';
    } else {
      message = 'Let\'s get packing';
    }

    return PlayCard(
      color: AppColors.primaryPurple,
      sticker: true,
      radius: 22,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 6,
                  strokeCap: StrokeCap.round,
                  backgroundColor: Colors.white.withValues(alpha: 0.22),
                  color: AppColors.sun,
                ),
                Center(
                  child: Text(
                    '${(progress * 100).round()}%',
                    style: AppTypography.labelLarge.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PACKING PROGRESS',
                  style: AppTypography.overline.copyWith(color: AppColors.butter),
                ),
                const SizedBox(height: 2),
                Text(
                  '$packed of ${items.length} packed',
                  style: AppTypography.headlineSmall.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(message, style: AppTypography.bodySmall.copyWith(color: Colors.white.withValues(alpha: 0.92))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategorySection extends ConsumerWidget {
  final TripEntity trip;
  final String category;
  final List<PackingItemEntity> items;
  final String uid;
  final void Function(PackingItemEntity) onRemove;

  const _CategorySection({
    required this.trip,
    required this.category,
    required this.items,
    required this.uid,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final packed = items.where((i) => i.isPacked).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              child: Row(
                children: [
                  Text(PackingCategories.emoji[category] ?? '📦', style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      PackingCategories.label[category] ?? 'Other',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLarge.copyWith(color: p.textPrimary),
                    ),
                  ),
                  Text(
                    '$packed/${items.length}',
                    style: AppTypography.caption.copyWith(
                      color: packed == items.length ? AppColors.success : p.textTertiary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            for (final item in items)
              _PackingRow(trip: trip, item: item, uid: uid, onRemove: () => onRemove(item)),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

class _PackingRow extends ConsumerWidget {
  final TripEntity trip;
  final PackingItemEntity item;
  final String uid;
  final VoidCallback onRemove;

  const _PackingRow({required this.trip, required this.item, required this.uid, required this.onRemove});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final notifier = ref.read(packingProvider(trip.id).notifier);

    return Dismissible(
      key: ValueKey('pack-${item.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onRemove(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: AppColors.error.withValues(alpha: 0.9),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: InkWell(
        onTap: () => runGuarded(context, () => notifier.togglePacked(item.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 8, 0),
          child: Row(
            children: [
              Checkbox(
                value: item.isPacked,
                onChanged: (_) => runGuarded(context, () => notifier.togglePacked(item.id)),
              ),
              Expanded(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 180),
                  style: AppTypography.bodyMedium.copyWith(
                    color: item.isPacked ? p.textTertiary : p.textPrimary,
                    decoration: item.isPacked ? TextDecoration.lineThrough : null,
                    decorationColor: p.textTertiary,
                  ),
                  child: Text(item.itemName, maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: 6),
              _AssigneeButton(trip: trip, item: item, uid: uid),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssigneeButton extends ConsumerWidget {
  final TripEntity trip;
  final PackingItemEntity item;
  final String uid;

  const _AssigneeButton({required this.trip, required this.item, required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final members = (ref.watch(tripByIdProvider(trip.id)) ?? trip).members;
    final assigned = item.assignedTo;
    final name = assigned == null
        ? null
        : (assigned == uid ? 'You' : AppFormatters.firstName(item.assignedToName ?? 'Member'));

    return PopupMenuButton<String>(
      tooltip: 'Who brings this?',
      position: PopupMenuPosition.under,
      onSelected: (value) => runGuarded(
        context,
        () => ref.read(packingProvider(trip.id).notifier).assign(item.id, value.isEmpty ? null : value),
      ),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: '',
          child: Row(
            children: [
              Icon(Icons.groups_2_outlined, size: 22, color: p.textSecondary),
              const SizedBox(width: 10),
              const Text('Anyone (group item)'),
            ],
          ),
        ),
        for (final m in members)
          PopupMenuItem(
            value: m.userId,
            child: Row(
              children: [
                UserAvatar(name: m.displayName, seed: m.userId, size: 24),
                const SizedBox(width: 10),
                Text(m.userId == uid ? 'Me' : m.displayName),
              ],
            ),
          ),
      ],
      child: Container(
        padding: EdgeInsets.fromLTRB(assigned == null ? 8 : 3, 3, 10, 3),
        decoration: BoxDecoration(
          color: assigned == uid ? AppColors.primaryPurple.withValues(alpha: 0.14) : p.surfaceAlt,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (assigned == null)
              Icon(Icons.person_add_alt_outlined, size: 16, color: p.textTertiary)
            else
              UserAvatar(name: item.assignedToName ?? 'Member', seed: assigned, size: 22),
            const SizedBox(width: 6),
            Text(
              name ?? 'Anyone',
              style: AppTypography.caption.copyWith(
                color: assigned == null ? p.textTertiary : p.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Add items sheet ──────────────────────────────────────────────────────────

Future<void> showAddPackingSheet(BuildContext context, TripEntity trip) {
  return showAppSheet(
    context,
    title: 'Add to packing list',
    subtitle: 'Tap suggestions or type your own.',
    builder: (_) => _AddPackingForm(trip: trip),
  );
}

class _AddPackingForm extends ConsumerStatefulWidget {
  final TripEntity trip;
  const _AddPackingForm({required this.trip});

  @override
  ConsumerState<_AddPackingForm> createState() => _AddPackingFormState();
}

class _AddPackingFormState extends ConsumerState<_AddPackingForm> {
  final _name = TextEditingController();
  final Set<String> _picked = {};
  String _category = 'other';
  String? _assignee;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  List<String> get _typed => _name.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  Future<void> _save() async {
    final typed = _typed;
    if (typed.isEmpty && _picked.isEmpty) {
      showSnack(context, 'Type an item or pick a suggestion', error: true);
      return;
    }
    setState(() => _saving = true);
    final notifier = ref.read(packingProvider(widget.trip.id).notifier);

    final byCategory = <String, List<String>>{};
    if (typed.isNotEmpty) byCategory[_category] = [...typed];
    for (final s in _picked) {
      byCategory.putIfAbsent(PackingCategories.suggestions[s] ?? 'other', () => []).add(s);
    }

    try {
      for (final entry in byCategory.entries) {
        await notifier.addItems(entry.value, category: entry.key, assignedTo: _assignee);
      }
      if (mounted) {
        final count = byCategory.values.fold<int>(0, (s, l) => s + l.length);
        Navigator.pop(context);
        showSnack(context, '${AppFormatters.plural(count, 'item')} added');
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
    final uid = ref.watch(currentUserIdProvider);
    final trip = ref.watch(tripByIdProvider(widget.trip.id)) ?? widget.trip;
    final existing = (ref.watch(packingProvider(widget.trip.id)).valueOrNull ?? const [])
        .map((i) => i.itemName.toLowerCase())
        .toSet();
    final suggestions =
        PackingCategories.suggestions.keys.where((s) => !existing.contains(s.toLowerCase())).toList();
    final count = _typed.length + _picked.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
          autofocus: suggestions.isEmpty,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: const InputDecoration(
            labelText: 'Item',
            hintText: 'e.g. Woollen cap, gloves',
            helperText: 'Separate with commas to add several',
            prefixIcon: Icon(Icons.edit_note_rounded),
          ),
        ),
        if (_typed.isNotEmpty) ...[
          const SizedBox(height: 14),
          const FieldLabel('Category'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in PackingCategories.all)
                ChoiceChip(
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                  label: Text('${PackingCategories.emoji[c]} ${PackingCategories.label[c]}'),
                  showCheckmark: false,
                ),
            ],
          ),
        ],
        if (suggestions.isNotEmpty) ...[
          const SizedBox(height: 16),
          const FieldLabel('Quick add'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in suggestions)
                FilterChip(
                  selected: _picked.contains(s),
                  onSelected: (on) => setState(() => on ? _picked.add(s) : _picked.remove(s)),
                  label: Text('${PackingCategories.emoji[PackingCategories.suggestions[s]] ?? ''} $s'),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        const FieldLabel('Who brings it?'),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: _assignee == null,
                  onSelected: (_) => setState(() => _assignee = null),
                  avatar: Icon(Icons.groups_2_outlined, size: 18, color: p.textSecondary),
                  label: const Text('Anyone'),
                  showCheckmark: false,
                ),
              ),
              for (final m in trip.members)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: _assignee == m.userId,
                    onSelected: (_) => setState(() => _assignee = m.userId),
                    avatar: UserAvatar(name: m.displayName, seed: m.userId, size: 24),
                    label: Text(m.userId == uid ? 'Me' : AppFormatters.firstName(m.displayName)),
                    showCheckmark: false,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        GradientButton(
          text: count <= 1 ? 'Add item' : 'Add $count items',
          icon: Icons.add_rounded,
          isLoading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}
