import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../domain/trip_entity.dart';
import '../providers/trip_provider.dart';

// ───────────────────────────── Create / edit trip ─────────────────────────────

/// Opens the create-trip sheet, or the edit sheet when [existing] is given.
Future<void> showTripFormSheet(BuildContext context, {TripEntity? existing}) {
  return showAppSheet(
    context,
    title: existing == null ? 'Plan a new trip' : 'Edit trip',
    subtitle: existing == null ? "You'll get an invite code to share with friends." : null,
    builder: (_) => _TripForm(existing: existing),
  );
}

class _TripForm extends ConsumerStatefulWidget {
  final TripEntity? existing;
  const _TripForm({this.existing});

  @override
  ConsumerState<_TripForm> createState() => _TripFormState();
}

class _TripFormState extends ConsumerState<_TripForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _destination;
  late final TextEditingController _description;
  late DateTimeRange _dates;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final t = widget.existing;
    _name = TextEditingController(text: t?.name ?? '');
    _destination = TextEditingController(text: t?.destination ?? '');
    _description = TextEditingController(text: t?.description ?? '');
    final today = AppFormatters.dateOnly(DateTime.now());
    _dates = t != null
        ? DateTimeRange(start: t.startDate, end: t.endDate)
        : DateTimeRange(start: today.add(const Duration(days: 7)), end: today.add(const Duration(days: 10)));
  }

  @override
  void dispose() {
    _name.dispose();
    _destination.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final today = AppFormatters.dateOnly(DateTime.now());
    final first = _dates.start.isBefore(today) ? _dates.start : today.subtract(const Duration(days: 365));
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _dates,
      firstDate: first,
      lastDate: today.add(const Duration(days: 365 * 3)),
      helpText: 'When is the trip?',
      saveText: 'Done',
    );
    if (picked != null) setState(() => _dates = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final notifier = ref.read(tripsProvider.notifier);
    final description = _description.text.trim().isEmpty ? null : _description.text.trim();
    final router = GoRouter.of(context);
    final navigator = Navigator.of(context);

    try {
      if (widget.existing == null) {
        final trip = await notifier.createTrip(
          name: _name.text.trim(),
          destination: _destination.text.trim(),
          description: description,
          startDate: _dates.start,
          endDate: _dates.end,
        );
        navigator.pop();
        // `invite=1` opens the invite sheet right away so friends can be added.
        if (trip != null) router.push('/trip/${trip.id}?invite=1');
      } else {
        await notifier.updateTrip(
          widget.existing!.id,
          name: _name.text.trim(),
          destination: _destination.text.trim(),
          description: description,
          startDate: _dates.start,
          endDate: _dates.end,
        );
        navigator.pop();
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
            controller: _name,
            validator: Validators.tripName,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Trip name',
              hintText: 'e.g. Goa Beach Weekend',
              prefixIcon: Icon(Icons.edit_note_rounded),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _destination,
            validator: (v) => Validators.required(v, 'Destination'),
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Destination',
              hintText: 'e.g. Goa, India',
              prefixIcon: Icon(Icons.place_outlined),
            ),
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: _pickDates,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.date_range_rounded, color: p.textTertiary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppFormatters.dateRange(_dates.start, _dates.end),
                          style: AppTypography.labelLarge.copyWith(color: p.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppFormatters.tripDuration(_dates.start, _dates.end),
                          style: AppTypography.caption.copyWith(color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Text('Change', style: AppTypography.labelMedium.copyWith(color: p.brand)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _description,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
              hintText: "What's the plan?",
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 24),
          GradientButton(
            text: widget.existing == null ? 'Create trip' : 'Save changes',
            icon: widget.existing == null ? Icons.rocket_launch_rounded : Icons.check_rounded,
            isLoading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Join trip ─────────────────────────────

Future<void> showJoinTripSheet(BuildContext context) {
  return showAppSheet(
    context,
    title: 'Join a trip',
    subtitle: 'Enter the 6-character code your friend shared.',
    builder: (_) => const _JoinForm(),
  );
}

class _JoinForm extends ConsumerStatefulWidget {
  const _JoinForm();

  @override
  ConsumerState<_JoinForm> createState() => _JoinFormState();
}

class _JoinFormState extends ConsumerState<_JoinForm> {
  final _code = TextEditingController();
  bool _joining = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    // Pull a 6-char code out of e.g. a shared invite message.
    final match = RegExp(r'\b[A-Z0-9]{6}\b').firstMatch(text.toUpperCase());
    if (match != null) {
      _code.text = match.group(0)!;
      setState(() => _error = null);
    } else if (mounted) {
      showSnack(context, 'No invite code found on the clipboard', error: true);
    }
  }

  Future<void> _join() async {
    final code = _code.text.trim().toUpperCase();
    if (code.length != 6) {
      setState(() => _error = 'Codes are 6 characters long');
      return;
    }
    setState(() {
      _joining = true;
      _error = null;
    });
    final router = GoRouter.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final trip = await ref.read(tripsProvider.notifier).joinTrip(code);
      navigator.pop();
      if (trip != null) {
        router.push('/trip/${trip.id}');
        messenger.showSnackBar(SnackBar(content: Text("You're in! Welcome to ${trip.name} 🎉")));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _joining = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _code,
          autofocus: true,
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.characters,
          maxLength: 6,
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]')),
            TextInputFormatter.withFunction(
              (oldValue, newValue) => newValue.copyWith(text: newValue.text.toUpperCase()),
            ),
          ],
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _join(),
          style: AppTypography.displaySmall.copyWith(
            color: p.textPrimary,
            letterSpacing: 10,
            fontWeight: FontWeight.w700,
          ),
          decoration: InputDecoration(
            hintText: 'ABC123',
            counterText: '',
            errorText: _error,
            errorMaxLines: 3,
            hintStyle: AppTypography.displaySmall.copyWith(
              color: p.textTertiary.withValues(alpha: 0.4),
              letterSpacing: 10,
            ),
            suffixIcon: IconButton(
              tooltip: 'Paste',
              icon: const Icon(Icons.content_paste_rounded),
              onPressed: _paste,
            ),
          ),
        ),
        const SizedBox(height: 20),
        GradientButton(
          text: 'Join trip',
          icon: Icons.group_add_rounded,
          isLoading: _joining,
          onPressed: _join,
        ),
      ],
    );
  }
}

// ───────────────────────────── Invite ─────────────────────────────

String inviteMessage(TripEntity trip) {
  final buffer = StringBuffer()
    ..writeln('Join my trip "${trip.name}" on TripBuddy! ✈️')
    ..writeln('${trip.destination} · ${AppFormatters.dateRange(trip.startDate, trip.endDate)}')
    ..writeln();
  if (AppConfig.hasDownloadUrl) {
    buffer
      ..writeln('1. Get the Android app: ${AppConfig.appDownloadUrl.trim()}')
      ..writeln('2. Create an account, tap "Join trip" and enter code: ${trip.inviteCode}');
  } else {
    buffer.writeln('Open the app → Join trip → enter code: ${trip.inviteCode}');
  }
  return buffer.toString().trimRight();
}

Future<void> shareInvite(BuildContext context, TripEntity trip) async {
  final box = context.findRenderObject() as RenderBox?;
  try {
    await SharePlus.instance.share(ShareParams(
      text: inviteMessage(trip),
      subject: 'Join ${trip.name} on TripBuddy',
      sharePositionOrigin: box != null ? box.localToGlobal(Offset.zero) & box.size : null,
    ));
  } catch (_) {
    if (context.mounted) await copyToClipboard(context, inviteMessage(trip), label: 'Invite');
  }
}

Future<void> showInviteSheet(BuildContext context, TripEntity trip) {
  return showAppSheet(
    context,
    title: 'Invite your crew',
    subtitle: 'Friends join by entering this code in the app.',
    builder: (sheetContext) {
      final p = sheetContext.palette;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: () => copyToClipboard(sheetContext, trip.inviteCode, label: 'Code'),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 22),
              decoration: BoxDecoration(
                color: AppColors.primaryPurple.withValues(alpha: p.isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.primaryPurple.withValues(alpha: 0.35), width: 1.5),
              ),
              child: Column(
                children: [
                  Text(
                    trip.inviteCode,
                    style: AppTypography.displayMedium.copyWith(
                      color: p.textPrimary,
                      letterSpacing: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('Tap to copy', style: AppTypography.caption.copyWith(color: p.textTertiary)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => copyToClipboard(sheetContext, inviteMessage(trip), label: 'Invite message'),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copy'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Builder(
                  builder: (buttonContext) => FilledButton.icon(
                    onPressed: () => shareInvite(buttonContext, trip),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('Share'),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}
