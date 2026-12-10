import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/design/tb.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/links.dart';
import '../../../../core/utils/ui.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../domain/itinerary_item_entity.dart';
import '../providers/itinerary_provider.dart';
import '../widgets/activity_sheet.dart';

const _coral = Color(0xFFFF8068);
const _coralShadow = Color(0xFFD95B48);

/// Day-by-day plan of a trip: a coral date strip, then a timeline of plans.
class ItineraryScreen extends ConsumerStatefulWidget {
  const ItineraryScreen({super.key, required this.tripId});
  final String tripId;

  @override
  ConsumerState<ItineraryScreen> createState() => _ItineraryScreenState();
}

class _ItineraryScreenState extends ConsumerState<ItineraryScreen> {
  DateTime? _picked;

  static DateTime _defaultDay(TripEntity trip, List<DateTime> days) {
    final today = AppFormatters.dateOnly(DateTime.now());
    if (trip.isOngoing && days.contains(today)) return today;
    return trip.days.first;
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(tripByIdProvider(widget.tripId));
    if (trip == null) {
      final loading = ref.watch(tripsProvider.select((s) => s.isLoading && !s.hasValue));
      return _MissingTrip(title: 'Itinerary', loading: loading);
    }

    final async = ref.watch(itineraryProvider(trip.id));
    final notifier = ref.read(itineraryProvider(trip.id).notifier);
    final items = async.valueOrNull ?? const <ItineraryItemEntity>[];

    final byDay = <DateTime, List<ItineraryItemEntity>>{};
    for (final item in items) {
      byDay.putIfAbsent(AppFormatters.dateOnly(item.date), () => []).add(item);
    }
    // Trip days plus any stray dates that have plans (before/after the trip).
    final days = {...trip.days, ...byDay.keys}.toList()..sort();
    final picked = _picked;
    final selected = picked != null && days.contains(picked) ? picked : _defaultDay(trip, days);

    void add() => showActivitySheet(context, trip: trip, initialDate: selected);

    Widget body;
    if (!async.hasValue && async.hasError) {
      body = _StateView(
        icon: 'close',
        tone: TbTone.coral,
        title: "Couldn't load the plan",
        body: friendlyError(async.error!),
        action: 'Try again',
        onAction: () => notifier.refresh(),
      );
    } else if (!async.hasValue) {
      body = const Center(child: CircularProgressIndicator(color: TB.blue));
    } else {
      final dayItems = byDay[selected] ?? const <ItineraryItemEntity>[];
      body = RefreshIndicator(
        color: TB.blue,
        onRefresh: () => pullRefresh(context, () => notifier.refresh(throwOnError: true)),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            _DaySummary(trip: trip, day: selected, count: dayItems.length),
            if (dayItems.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: _EmptyDay(day: selected, onAdd: add),
              )
            else
              _Timeline(trip: trip, items: dayItems),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: TB.bg,
      appBar: TbSubHeader(
        title: 'Itinerary',
        subtitle: '${trip.name} · ${AppFormatters.dateRange(trip.startDate, trip.endDate)}',
        action: TbPrimaryIconButton(tooltip: 'Add a plan', onTap: add),
      ),
      body: TbDotted(
        child: Column(
          children: [
            _DateStrip(
              trip: trip,
              days: days,
              selected: selected,
              withPlans: byDay.keys.toSet(),
              onSelect: (d) => setState(() => _picked = d),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Date strip ─────────────────────────────

class _DateStrip extends StatefulWidget {
  final TripEntity trip;
  final List<DateTime> days;
  final DateTime selected;
  final Set<DateTime> withPlans;
  final ValueChanged<DateTime> onSelect;

  const _DateStrip({
    required this.trip,
    required this.days,
    required this.selected,
    required this.withPlans,
    required this.onSelect,
  });

  @override
  State<_DateStrip> createState() => _DateStripState();
}

class _DateStripState extends State<_DateStrip> {
  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(animate: false));
  }

  @override
  void didUpdateWidget(covariant _DateStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(animate: true));
    }
  }

  void _reveal({required bool animate}) {
    final ctx = _selectedKey.currentContext;
    if (!mounted || ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.5,
      duration: animate ? const Duration(milliseconds: 250) : Duration.zero,
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = AppFormatters.dateOnly(DateTime.now());
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: TB.border))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 16, 7, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final day in widget.days)
              Padding(
                padding: const EdgeInsets.only(right: 7),
                child: _DayChip(
                  key: day == widget.selected ? _selectedKey : null,
                  day: day,
                  dayNumber: widget.trip.dayNumberOf(day),
                  selected: day == widget.selected,
                  isToday: day == today,
                  hasPlans: widget.withPlans.contains(day),
                  onTap: () => widget.onSelect(day),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  final DateTime day;
  final int dayNumber;
  final bool selected;
  final bool isToday;
  final bool hasPlans;
  final VoidCallback onTap;

  const _DayChip({
    super.key,
    required this.day,
    required this.dayNumber,
    required this.selected,
    required this.isToday,
    required this.hasPlans,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const grey = Color(0xFF8C95A7);
    final fg = selected ? Colors.white : grey;
    final numberColor = selected ? Colors.white : (isToday ? _coral : grey);
    final radius = BorderRadius.circular(13);

    return Semantics(
      selected: selected,
      button: true,
      label: '${DateFormat('EEEE, d MMMM').format(day)}${hasPlans ? ', has plans' : ''}',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected ? _coral : Colors.transparent,
          borderRadius: radius,
          boxShadow: selected ? const [BoxShadow(color: _coralShadow, offset: Offset(0, 5))] : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 61, minHeight: 65),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 7),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      DateFormat('EEE').format(day).toUpperCase(),
                      style: TB.label(11, color: fg, spacing: 0.6),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${day.day}',
                      style: TB.t(19, color: numberColor, weight: FontWeight.w800, height: 1.1),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hasPlans ? (selected ? Colors.white : _coral) : Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Day summary ─────────────────────────────

class _DaySummary extends StatelessWidget {
  final TripEntity trip;
  final DateTime day;
  final int count;
  const _DaySummary({required this.trip, required this.day, required this.count});

  @override
  Widget build(BuildContext context) {
    final n = trip.dayNumberOf(day);
    final inTrip = n >= 1 && n <= trip.durationDays;
    final isToday = AppFormatters.dateOnly(DateTime.now()) == day;
    final eyebrow = [
      inTrip ? 'Day $n' : (n < 1 ? 'Before the trip' : 'After the trip'),
      if (isToday) 'Today',
    ].join(' · ');
    final place = trip.destination.split(',').first.trim();
    final weekday = DateFormat('EEEE').format(day);
    final title = place.isEmpty ? '$weekday, ${DateFormat('d MMMM').format(day)}' : '$weekday in $place';
    final subtitle = [
      count == 0 ? 'Nothing planned yet' : AppFormatters.plural(count, 'plan'),
      AppFormatters.dateWithDay(day),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(eyebrow.toUpperCase(), style: TB.label(11, color: TB.blue, spacing: 1.3)),
          const SizedBox(height: 5),
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TB.h(22)),
          const SizedBox(height: 5),
          Text(subtitle, style: TB.t(13, color: TB.muted)),
        ],
      ),
    );
  }
}

class _EmptyDay extends StatelessWidget {
  final DateTime day;
  final VoidCallback onAdd;
  const _EmptyDay({required this.day, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return TbCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      child: Column(
        children: [
          const TbIconBox('calendar', tone: TbTone.coral, size: 52),
          const SizedBox(height: 12),
          Text('Nothing planned yet', textAlign: TextAlign.center, style: TB.h(17)),
          const SizedBox(height: 4),
          Text(
            'Add a sightseeing stop, a meal or a train ride. Everyone in the trip sees it right away.',
            textAlign: TextAlign.center,
            style: TB.t(13, color: TB.muted),
          ),
          const SizedBox(height: 16),
          TbOutlineButton(
            label: 'Add a plan for ${DateFormat('EEEE').format(day)}',
            icon: 'plus',
            foreground: TB.blue,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Timeline ─────────────────────────────

class _Timeline extends StatelessWidget {
  final TripEntity trip;
  final List<ItineraryItemEntity> items;
  const _Timeline({required this.trip, required this.items});

  @override
  Widget build(BuildContext context) {
    // The time column grows with the text size so "12:30" never clips.
    final timeWidth = MediaQuery.textScalerOf(context).scale(40).clamp(40.0, 64.0);
    const pad = 20.0;
    const gap = 8.0;
    const dotColumn = 10.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(pad, 10, pad, 10),
      child: Stack(
        children: [
          Positioned(
            left: timeWidth + gap + dotColumn / 2 - 0.5,
            top: 11,
            bottom: 24,
            child: const SizedBox(width: 1, child: ColoredBox(color: Color(0xFFDFE3EB))),
          ),
          Column(
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: timeWidth, child: _TimeLabel(start: item.startTime)),
                      const SizedBox(width: gap),
                      const SizedBox(
                        width: dotColumn,
                        child: Padding(padding: EdgeInsets.only(top: 6), child: _Dot()),
                      ),
                      const SizedBox(width: gap),
                      Expanded(child: _EventCard(trip: trip, item: item)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeLabel extends StatelessWidget {
  final DateTime? start;
  const _TimeLabel({required this.start});

  @override
  Widget build(BuildContext context) {
    final s = start;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            s == null ? 'Any' : DateFormat('h:mm').format(s),
            textAlign: TextAlign.right,
            style: TB.t(12, weight: FontWeight.w700),
          ),
          Text(
            s == null ? 'time' : DateFormat('a').format(s),
            textAlign: TextAlign.right,
            style: TB.t(10, color: TB.muted, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: TB.blue,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(color: Color(0xFFAEBEFF), spreadRadius: 2)],
        ),
      ),
    );
  }
}

(Color, Color) _categoryColors(String category) => TbIconBox.colors(switch (category) {
      'activity' => TbTone.blue,
      'food' => TbTone.amber,
      'transport' => TbTone.sky,
      'stay' => TbTone.purple,
      'shopping' => TbTone.coral,
      _ => TbTone.violet,
    });

class _EventCard extends ConsumerWidget {
  final TripEntity trip;
  final ItineraryItemEntity item;
  const _EventCard({required this.trip, required this.item});

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await confirmAction(
      context,
      title: 'Delete "${item.title}"?',
      message: 'This removes it from the plan for everyone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (ok && context.mounted) {
      await runGuarded(context, () => ref.read(itineraryProvider(trip.id).notifier).removeItem(item.id));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (pillBg, pillFg) = _categoryColors(item.category);
    final description = (item.description ?? '').trim();
    final location = (item.location ?? '').trim();
    final start = item.startTime;
    final end = item.endTime;

    return TbCard(
      radius: 15,
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 14),
      onTap: () => showActivitySheet(context, trip: trip, existing: item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TbPill(categoryLabel(item.category), background: pillBg, foreground: pillFg),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'More',
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                onSelected: (v) {
                  if (v == 'edit') showActivitySheet(context, trip: trip, existing: item);
                  if (v == 'maps') openInMaps(context, location);
                  if (v == 'delete') _delete(context, ref);
                },
                itemBuilder: (_) => [
                  _menuItem('edit', 'edit', 'Edit'),
                  if (location.isNotEmpty) _menuItem('maps', 'pin', 'Open in Maps'),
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
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Text(item.title, style: TB.h(15.5)),
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TB.t(12.5, color: TB.muted),
              ),
            ),
          ],
          if (location.isNotEmpty) ...[
            const SizedBox(height: 7),
            InkWell(
              onTap: () => openInMaps(context, location),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: TbIcon('pin', size: 15, color: TB.muted),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        location,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TB.t(12, color: TB.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (start != null && end != null)
            Container(
              margin: const EdgeInsets.only(top: 12, right: 10),
              padding: const EdgeInsets.only(top: 10),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: TB.border))),
              child: Row(
                children: [
                  const TbIcon('calendar', size: 14, color: TB.faint),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${AppFormatters.time(start)} – ${AppFormatters.time(end)}',
                      style: TB.t(11.5, color: TB.muted, weight: FontWeight.w600),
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

// ───────────────────────────── States ─────────────────────────────

class _StateView extends StatelessWidget {
  final String icon;
  final TbTone tone;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  const _StateView({
    required this.icon,
    required this.tone,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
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
              SizedBox(width: 240, child: TbPrimaryButton(label: action!, onPressed: onAction)),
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
