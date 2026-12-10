import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/tb.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../domain/packing_item_entity.dart';
import '../providers/packing_provider.dart';

enum _Filter { all, mine, shared }

/// Shared packing checklist, opened from the trip's "Plan together" tiles.
class PackingScreen extends ConsumerStatefulWidget {
  const PackingScreen({super.key, required this.tripId});
  final String tripId;

  @override
  ConsumerState<PackingScreen> createState() => _PackingScreenState();
}

class _PackingScreenState extends ConsumerState<PackingScreen> {
  _Filter _filter = _Filter.all;

  Future<void> _remove(String tripId, PackingItemEntity item) async {
    final notifier = ref.read(packingProvider(tripId).notifier);
    try {
      await notifier.removeItem(item.id);
      if (!mounted) return;
      showSnack(
        context,
        'Removed "${item.itemName}"',
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => notifier
              .addItems([item.itemName], category: item.category, assignedTo: item.assignedTo)
              .catchError((Object e) {
            if (mounted) showSnack(context, friendlyError(e), error: true);
          }),
        ),
      );
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(tripByIdProvider(widget.tripId));
    if (trip == null) {
      final loading = ref.watch(tripsProvider.select((s) => s.isLoading && !s.hasValue));
      return _MissingTrip(title: 'Packing list', loading: loading);
    }

    return Scaffold(
      backgroundColor: TB.bg,
      appBar: TbSubHeader(
        title: 'Packing list',
        subtitle: trip.name,
        action: TbPrimaryIconButton(tooltip: 'Add items', onTap: () => showAddPackingSheet(context, trip)),
      ),
      body: TbDotted(child: _buildBody(trip)),
    );
  }

  Widget _buildBody(TripEntity trip) {
    final async = ref.watch(packingProvider(trip.id));
    final notifier = ref.read(packingProvider(trip.id).notifier);
    final uid = ref.watch(currentUserIdProvider);

    if (!async.hasValue) {
      if (async.hasError) {
        return _StateView(
          icon: 'close',
          tone: TbTone.coral,
          title: "Couldn't load the list",
          body: friendlyError(async.error!),
          action: 'Try again',
          onAction: () => notifier.refresh(),
        );
      }
      return const Center(child: CircularProgressIndicator(color: TB.blue));
    }

    final items = async.requireValue;
    Future<void> onRefresh() => pullRefresh(context, () => notifier.refresh(throwOnError: true));

    if (items.isEmpty) {
      return RefreshIndicator(
        color: TB.blue,
        onRefresh: onRefresh,
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: _StateView(
                icon: 'bag',
                tone: TbTone.green,
                title: 'Nothing to pack yet',
                body: 'Make a shared checklist so nobody forgets the charger (again).',
                action: 'Add items',
                actionIcon: 'plus',
                onAction: () => showAddPackingSheet(context, trip),
              ),
            ),
          ),
        ),
      );
    }

    final mineCount = items.where((i) => i.assignedTo == uid).length;
    final groupCount = items.where((i) => i.assignedTo == null).length;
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
    final packed = items.where((i) => i.isPacked).length;

    return RefreshIndicator(
      color: TB.blue,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 40),
        children: [
          _Summary(items: items, uid: uid),
          const SizedBox(height: 14),
          TbProgress(value: items.isEmpty ? 0 : packed / items.length),
          const SizedBox(height: 22),
          TbFilterTabs<_Filter>(
            options: [
              (_Filter.all, 'All (${items.length})'),
              (_Filter.mine, 'Mine ($mineCount)'),
              (_Filter.shared, 'Group ($groupCount)'),
            ],
            selected: _filter,
            onChanged: (f) => setState(() => _filter = f),
          ),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
              child: Text(
                _filter == _Filter.mine
                    ? 'Nothing assigned to you. Tap the person bubble on any item to claim it.'
                    : 'Everything here has an owner.',
                textAlign: TextAlign.center,
                style: TB.t(13.5, color: TB.muted),
              ),
            ),
          for (final cat in categories)
            _CategorySection(
              trip: trip,
              category: cat,
              items: byCategory[cat]!,
              uid: uid,
              onRemove: (item) => _remove(trip.id, item),
            ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              onTap: () => showAddPackingSheet(context, trip),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const TbIcon('plus', size: 18, color: TB.blue),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text('Add an item', style: TB.t(13.5, color: TB.blue, weight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Summary ─────────────────────────────

class _Summary extends StatelessWidget {
  final List<PackingItemEntity> items;
  final String uid;
  const _Summary({required this.items, required this.uid});

  @override
  Widget build(BuildContext context) {
    final packed = items.where((i) => i.isPacked).length;
    final progress = items.isEmpty ? 0.0 : packed / items.length;
    final minePending = items.where((i) => i.assignedTo == uid && !i.isPacked).length;

    final String message;
    if (packed == items.length) {
      message = "All packed — you're ready to go!";
    } else if (minePending > 0) {
      message = '${AppFormatters.plural(minePending, 'item')} still on you';
    } else if (progress >= 0.5) {
      message = 'More than halfway there';
    } else {
      message = "Let's get packing";
    }

    final ring = MediaQuery.textScalerOf(context).scale(58).clamp(58.0, 80.0);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: TB.blue,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0xFF4437A8), offset: Offset(0, 5))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$packed/${items.length}',
                  style: TB.t(26, color: Colors.white, weight: FontWeight.w800, height: 1.1),
                ),
                const SizedBox(height: 3),
                Text('items packed', style: TB.t(12, color: Colors.white.withValues(alpha: 0.78))),
                const SizedBox(height: 8),
                Text(message, style: TB.t(12.5, color: TB.butter, weight: FontWeight.w700)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: ring,
            height: ring,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 5,
                  strokeCap: StrokeCap.round,
                  backgroundColor: Colors.white.withValues(alpha: 0.22),
                  color: TB.sun,
                ),
                Center(
                  child: Text(
                    '${(progress * 100).round()}%',
                    style: TB.t(13, color: Colors.white, weight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Category ─────────────────────────────

TbTone _categoryTone(String category) => switch (category) {
      'clothing' => TbTone.blue,
      'toiletries' => TbTone.sky,
      'electronics' => TbTone.violet,
      'documents' => TbTone.amber,
      'medicine' => TbTone.coral,
      'food' => TbTone.yellow,
      'gear' => TbTone.green,
      _ => TbTone.purple,
    };

class _CategorySection extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final packed = items.where((i) => i.isPacked).length;
    final (tileBg, _) = TbIconBox.colors(_categoryTone(category));

    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: tileBg, borderRadius: BorderRadius.circular(11)),
                  child: Text(PackingCategories.emoji[category] ?? '📦', style: const TextStyle(fontSize: 18)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        PackingCategories.label[category] ?? 'Other',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TB.h(16),
                      ),
                      const SizedBox(height: 2),
                      Text('$packed of ${items.length} packed', style: TB.t(11.5, color: TB.muted)),
                    ],
                  ),
                ),
                if (packed == items.length) ...[
                  const SizedBox(width: 8),
                  const TbPill.green('Done'),
                ],
              ],
            ),
          ),
          TbCard(
            padding: EdgeInsets.zero,
            radius: 16,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14.5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const Divider(height: 1, thickness: 1, color: TB.border),
                    _PackingRow(trip: trip, item: items[i], uid: uid, onRemove: () => onRemove(items[i])),
                  ],
                ],
              ),
            ),
          ),
        ],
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
    final notifier = ref.read(packingProvider(trip.id).notifier);
    void toggle() => runGuarded(context, () => notifier.togglePacked(item.id));
    const doneGrey = Color(0xFF9BA2B1);

    return Dismissible(
      key: ValueKey('pack-${item.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onRemove(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: TB.red,
        child: const TbIcon('trash', size: 20, color: Colors.white),
      ),
      child: Material(
        color: Colors.white,
        child: InkWell(
          onTap: toggle,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 55),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
              child: Row(
                children: [
                  Semantics(
                    checked: item.isPacked,
                    label: item.itemName,
                    excludeSemantics: true,
                    child: _CheckBox(checked: item.isPacked),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 180),
                      style: TB.t(14, color: item.isPacked ? doneGrey : TB.navy).copyWith(
                        decoration: item.isPacked ? TextDecoration.lineThrough : TextDecoration.none,
                        decorationColor: doneGrey,
                      ),
                      child: Text(item.itemName, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _AssigneeButton(trip: trip, item: item, uid: uid),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckBox extends StatelessWidget {
  final bool checked;
  const _CheckBox({required this.checked});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 21,
      height: 21,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: checked ? TB.blue : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: checked ? TB.blue : const Color(0xFFCBD1DC), width: 1.5),
      ),
      child: checked ? const TbIcon('check', size: 15, color: Colors.white) : null,
    );
  }
}

class _AssigneeButton extends ConsumerWidget {
  final TripEntity trip;
  final PackingItemEntity item;
  final String uid;

  const _AssigneeButton({required this.trip, required this.item, required this.uid});

  PopupMenuItem<String> _option(String value, Widget leading, String label, bool selected) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          leading,
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TB.t(14, weight: selected ? FontWeight.w700 : FontWeight.w500),
            ),
          ),
          if (selected) const TbIcon('check', size: 17, color: TB.blue),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = (ref.watch(tripByIdProvider(trip.id)) ?? trip).members;
    final assigned = item.assignedTo;

    return PopupMenuButton<String>(
      tooltip: assigned == null
          ? 'Who brings this?'
          : (assigned == uid ? 'You bring this' : '${item.assignedToName ?? 'Member'} brings this'),
      position: PopupMenuPosition.under,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (value) => runGuarded(
        context,
        () => ref.read(packingProvider(trip.id).notifier).assign(item.id, value.isEmpty ? null : value),
      ),
      itemBuilder: (_) => [
        _option(
          '',
          const SizedBox(width: 26, child: Center(child: TbIcon('users', size: 19, color: TB.muted))),
          'Anyone (group item)',
          assigned == null,
        ),
        for (final m in members)
          _option(
            m.userId,
            UserAvatar(name: m.displayName, seed: m.userId, size: 26),
            m.userId == uid ? 'Me' : m.displayName,
            assigned == m.userId,
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: assigned == null
            ? Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: TB.softGrey,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const TbIcon('user', size: 14, color: TB.faint),
              )
            : UserAvatar(
                name: item.assignedToName ?? 'Member',
                seed: assigned,
                size: 28,
                borderColor: assigned == uid ? TB.blue : Colors.white,
              ),
      ),
    );
  }
}

// ───────────────────────────── Add items sheet ─────────────────────────────

/// Sheet to add one or more packing items (typed or quick-add suggestions).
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
        const FieldLabel('Item'),
        TextField(
          controller: _name,
          autofocus: suggestions.isEmpty,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          style: TB.t(14),
          decoration: const InputDecoration(
            hintText: 'e.g. Woollen cap, gloves',
            helperText: 'Separate with commas to add several',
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
                _Choice(
                  label: '${PackingCategories.emoji[c]} ${PackingCategories.label[c]}',
                  selected: _category == c,
                  onTap: () => setState(() => _category = c),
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
                _Choice(
                  label: '${PackingCategories.emoji[PackingCategories.suggestions[s]] ?? ''} $s',
                  selected: _picked.contains(s),
                  onTap: () => setState(() {
                    if (!_picked.remove(s)) _picked.add(s);
                  }),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        const FieldLabel('Who brings it?'),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _Choice(
                label: 'Anyone',
                leading: const TbIcon('users', size: 17, color: TB.muted),
                selected: _assignee == null,
                onTap: () => setState(() => _assignee = null),
              ),
              for (final m in trip.members) ...[
                const SizedBox(width: 8),
                _Choice(
                  label: m.userId == uid ? 'Me' : AppFormatters.firstName(m.displayName),
                  leading: UserAvatar(name: m.displayName, seed: m.userId, size: 24),
                  selected: _assignee == m.userId,
                  onTap: () => setState(() => _assignee = m.userId),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        TbPrimaryButton(
          label: count <= 1 ? 'Add item' : 'Add $count items',
          icon: 'plus',
          loading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}

/// Selectable rounded chip used in the add sheet.
class _Choice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;

  const _Choice({required this.label, required this.selected, required this.onTap, this.leading});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFF1EDFF) : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? TB.blue : const Color(0xFFD9CFE3), width: 1.5),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: EdgeInsets.fromLTRB(leading != null ? 6 : 13, 7, 13, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 6)],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TB.t(
                    13,
                    color: selected ? const Color(0xFF4E40BF) : TB.navy,
                    weight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── States ─────────────────────────────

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
