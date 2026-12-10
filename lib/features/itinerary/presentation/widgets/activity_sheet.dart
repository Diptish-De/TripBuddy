import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../domain/itinerary_item_entity.dart';
import '../providers/itinerary_provider.dart';

const itineraryCategories = ['activity', 'food', 'transport', 'stay', 'shopping', 'other'];

String categoryLabel(String c) => c[0].toUpperCase() + c.substring(1);

Future<void> showActivitySheet(
  BuildContext context, {
  required TripEntity trip,
  ItineraryItemEntity? existing,
  DateTime? initialDate,
}) {
  return showAppSheet(
    context,
    title: existing == null ? 'Add to plan' : 'Edit plan',
    builder: (_) => _ActivityForm(trip: trip, existing: existing, initialDate: initialDate),
  );
}

class _ActivityForm extends ConsumerStatefulWidget {
  final TripEntity trip;
  final ItineraryItemEntity? existing;
  final DateTime? initialDate;
  const _ActivityForm({required this.trip, this.existing, this.initialDate});

  @override
  ConsumerState<_ActivityForm> createState() => _ActivityFormState();
}

class _ActivityFormState extends ConsumerState<_ActivityForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _notes;
  late String _category;
  late DateTime _date;
  TimeOfDay? _start;
  TimeOfDay? _end;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _location = TextEditingController(text: e?.location ?? '');
    _notes = TextEditingController(text: e?.description ?? '');
    _category = e?.category ?? 'activity';
    if (!itineraryCategories.contains(_category)) _category = 'other';

    final today = AppFormatters.dateOnly(DateTime.now());
    final trip = widget.trip;
    final defaultDate = trip.isOngoing ? today : AppFormatters.dateOnly(trip.startDate);
    _date = AppFormatters.dateOnly(e?.date ?? widget.initialDate ?? defaultDate);
    if (e?.startTime != null) _start = TimeOfDay.fromDateTime(e!.startTime!);
    if (e?.endTime != null) _end = TimeOfDay.fromDateTime(e!.endTime!);
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  DateTime? _combine(TimeOfDay? t) =>
      t == null ? null : DateTime(_date.year, _date.month, _date.day, t.hour, t.minute);

  Future<void> _pickTime({required bool start}) async {
    final initial = (start ? _start : _end) ?? (start ? const TimeOfDay(hour: 9, minute: 0) : _start ?? const TimeOfDay(hour: 10, minute: 0));
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
      } else {
        _end = picked;
      }
    });
  }

  Future<void> _pickOtherDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = AppFormatters.dateOnly(picked));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final notifier = ref.read(itineraryProvider(widget.trip.id).notifier);
    final location = _location.text.trim().isEmpty ? null : _location.text.trim();
    final notes = _notes.text.trim().isEmpty ? null : _notes.text.trim();
    try {
      final existing = widget.existing;
      if (existing == null) {
        await notifier.addItem(
          title: _title.text.trim(),
          description: notes,
          location: location,
          date: _date,
          startTime: _combine(_start),
          endTime: _combine(_end),
          category: _category,
        );
      } else {
        await notifier.updateItem(ItineraryItemEntity(
          id: existing.id,
          tripId: existing.tripId,
          title: _title.text.trim(),
          description: notes,
          location: location,
          date: _date,
          startTime: _combine(_start),
          endTime: _combine(_end),
          category: _category,
          addedBy: existing.addedBy,
          sortOrder: existing.sortOrder,
          createdAt: existing.createdAt,
        ));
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
    final p = context.palette;
    final trip = widget.trip;
    final days = trip.days;
    final dateInTrip = days.contains(_date);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _title,
            autofocus: widget.existing == null,
            textCapitalization: TextCapitalization.sentences,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'What are you doing?' : null,
            decoration: const InputDecoration(
              labelText: 'What',
              hintText: 'e.g. Sunrise at Tiger Hill',
            ),
          ),
          const SizedBox(height: 16),
          const FieldLabel('Type'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in itineraryCategories)
                ChoiceChip(
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                  avatar: Icon(AppColors.getCategoryIcon(c), size: 16, color: AppColors.getCategoryColor(c)),
                  label: Text(categoryLabel(c)),
                  // Dark text on the pale selected colour so it stays readable.
                  labelStyle: TextStyle(
                    color: _category == c ? Color.lerp(AppColors.getCategoryColor(c), Colors.black, 0.35) : p.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  showCheckmark: false,
                  selectedColor: AppColors.getCategoryColor(c).withValues(alpha: p.isDark ? 0.28 : 0.16),
                  side: BorderSide(
                    color: _category == c ? AppColors.getCategoryColor(c) : p.border,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const FieldLabel('Day'),
          SizedBox(
            height: 58,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final d in days)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _DayChip(
                      label: 'Day ${trip.dayNumberOf(d)}',
                      sub: AppFormatters.dateShort(d),
                      selected: _date == d,
                      onTap: () => setState(() => _date = d),
                    ),
                  ),
                _DayChip(
                  label: dateInTrip ? 'Other' : AppFormatters.dateShort(_date),
                  sub: dateInTrip ? 'date' : 'other date',
                  selected: !dateInTrip,
                  icon: Icons.calendar_month_rounded,
                  onTap: _pickOtherDate,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const FieldLabel('Time (optional)'),
          Row(
            children: [
              Expanded(
                child: _TimeButton(
                  label: 'Starts',
                  value: _start,
                  onTap: () => _pickTime(start: true),
                  onClear: () => setState(() => _start = null),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TimeButton(
                  label: 'Ends',
                  value: _end,
                  onTap: () => _pickTime(start: false),
                  onClear: () => setState(() => _end = null),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _location,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Where (optional)',
              hintText: 'Place or address — opens in Maps',
              prefixIcon: Icon(Icons.place_outlined),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _notes,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              hintText: 'Booking ref, what to carry…',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 22),
          GradientButton(
            text: widget.existing == null ? 'Add to plan' : 'Save changes',
            icon: widget.existing == null ? Icons.add_rounded : Icons.check_rounded,
            isLoading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  final String label;
  final String sub;
  final bool selected;
  final IconData? icon;
  final VoidCallback onTap;

  const _DayChip({required this.label, required this.sub, required this.selected, required this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          gradient: selected ? AppColors.primaryGradient : null,
          color: selected ? null : p.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? Colors.transparent : p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: selected ? Colors.white : p.textSecondary),
              const SizedBox(width: 6),
            ],
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.labelMedium.copyWith(
                    color: selected ? Colors.white : p.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  sub,
                  style: AppTypography.caption.copyWith(
                    color: selected ? Colors.white.withValues(alpha: 0.85) : p.textTertiary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  final String label;
  final TimeOfDay? value;
  final VoidCallback onTap;
  final VoidCallback onClear;

  const _TimeButton({required this.label, required this.value, required this.onTap, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: [
            Icon(Icons.schedule_rounded, size: 18, color: p.textTertiary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppTypography.caption.copyWith(color: p.textTertiary)),
                  Text(
                    value == null ? 'Set time' : AppFormatters.timeFromTimeOfDay(value!.hour, value!.minute),
                    style: AppTypography.labelMedium.copyWith(
                      color: value == null ? p.textSecondary : p.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            if (value != null)
              IconButton(
                tooltip: 'Clear',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close_rounded, size: 18, color: p.textTertiary),
                onPressed: onClear,
              ),
          ],
        ),
      ),
    );
  }
}
