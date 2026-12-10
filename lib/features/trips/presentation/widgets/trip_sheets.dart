import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/design/tb.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/qr_tile.dart';
import '../../../shell/shell_providers.dart';
import '../../domain/trip_entity.dart';
import '../providers/trip_provider.dart';
import '../screens/scan_join_screen.dart';

// ───────────────────────────── Create / edit trip ─────────────────────────────

/// Opens the create-trip sheet, or the edit sheet when [existing] is given.
Future<void> showTripFormSheet(BuildContext context, {TripEntity? existing}) {
  return showAppSheet(
    context,
    title: existing == null ? 'Plan a new trip' : 'Edit trip',
    subtitle: existing == null ? "Next you'll get a QR code to invite your friends." : null,
    builder: (_) => _TripForm(existing: existing, opener: context),
  );
}

class _TripForm extends ConsumerStatefulWidget {
  final TripEntity? existing;
  final BuildContext opener;
  const _TripForm({this.existing, required this.opener});

  @override
  ConsumerState<_TripForm> createState() => _TripFormState();
}

class _TripFormState extends ConsumerState<_TripForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _destination;
  late final TextEditingController _description;
  late final TextEditingController _budget;
  late DateTimeRange _dates;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final t = widget.existing;
    _name = TextEditingController(text: t?.name ?? '');
    _destination = TextEditingController(text: t?.destination ?? '');
    _description = TextEditingController(text: t?.description ?? '');
    _budget = TextEditingController(text: t?.hasBudget == true ? _plain(t!.budget!) : '');
    final today = AppFormatters.dateOnly(DateTime.now());
    _dates = t != null
        ? DateTimeRange(start: t.startDate, end: t.endDate)
        : DateTimeRange(start: today.add(const Duration(days: 7)), end: today.add(const Duration(days: 10)));
  }

  static String _plain(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);

  @override
  void dispose() {
    _name.dispose();
    _destination.dispose();
    _description.dispose();
    _budget.dispose();
    super.dispose();
  }

  double? get _budgetValue {
    final text = _budget.text.replaceAll(',', '').trim();
    if (text.isEmpty) return null;
    return double.tryParse(text);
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
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final notifier = ref.read(tripsProvider.notifier);
    final description = _description.text.trim().isEmpty ? null : _description.text.trim();
    final navigator = Navigator.of(context);
    final opener = widget.opener;
    final budget = _budgetValue;

    try {
      final existing = widget.existing;
      if (existing == null) {
        final trip = await notifier.createTrip(
          name: _name.text.trim(),
          destination: _destination.text.trim(),
          description: description,
          startDate: _dates.start,
          endDate: _dates.end,
          budget: budget,
        );
        if (trip != null) openTripTab(ref, trip.id);
        navigator.pop();
        // Straight to the invite QR so friends can join.
        if (trip != null && opener.mounted) await showInviteSheet(opener, trip);
      } else {
        await notifier.updateTrip(
          existing.id,
          name: _name.text.trim(),
          destination: _destination.text.trim(),
          description: description,
          startDate: _dates.start,
          endDate: _dates.end,
          budget: budget,
          budgetChanged: budget != existing.budget,
        );
        navigator.pop();
        if (opener.mounted) showSnack(opener, 'Trip updated');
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
          const FieldLabel('Trip name'),
          TextFormField(
            controller: _name,
            validator: Validators.tripName,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(hintText: 'e.g. Goa Beach Weekend'),
          ),
          const SizedBox(height: 14),
          const FieldLabel('Where to?'),
          TextFormField(
            controller: _destination,
            validator: (v) => Validators.required(v, 'Destination'),
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              hintText: 'e.g. Goa, India',
              prefixIcon: Padding(padding: EdgeInsets.all(13), child: TbIcon('pin', size: 20, color: TB.faint)),
            ),
          ),
          const SizedBox(height: 14),
          const FieldLabel('Dates'),
          Material(
            color: TB.inputFill,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: TB.border),
            ),
            child: InkWell(
              onTap: _pickDates,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const TbIcon('calendar', size: 20, color: TB.faint),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppFormatters.dateRange(_dates.start, _dates.end),
                            style: TB.t(14, weight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(AppFormatters.tripDuration(_dates.start, _dates.end), style: TB.t(12, color: TB.muted)),
                        ],
                      ),
                    ),
                    Text('Change', style: TB.t(13, color: TB.blue, weight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const FieldLabel('Group budget (optional)'),
          TextFormField(
            controller: _budget,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            textInputAction: TextInputAction.next,
            validator: (v) {
              final text = (v ?? '').replaceAll(',', '').trim();
              if (text.isEmpty) return null;
              final n = double.tryParse(text);
              if (n == null || n <= 0) return 'Enter an amount, or leave it empty';
              if (n > 99999999) return 'That budget is too big';
              return null;
            },
            decoration: InputDecoration(
              hintText: 'e.g. 50000',
              prefixText: '₹ ',
              prefixStyle: TB.t(15, weight: FontWeight.w700),
              helperText: 'Everyone sees how much of it is left.',
            ),
          ),
          const SizedBox(height: 14),
          const FieldLabel('Description (optional)'),
          TextFormField(
            controller: _description,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(hintText: "What's the plan?"),
          ),
          const SizedBox(height: 24),
          TbPrimaryButton(
            label: widget.existing == null ? 'Create trip' : 'Save changes',
            icon: widget.existing == null ? 'plus' : 'check',
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Join trip ─────────────────────────────

Future<void> showJoinTripSheet(BuildContext context, {String? code}) {
  return showAppSheet(
    context,
    title: 'Join a trip',
    subtitle: canScanQr
        ? "Scan your friend's trip QR, or type the 6-character code."
        : 'Enter the 6-character code your friend shared.',
    builder: (_) => _JoinForm(opener: context, initialCode: code),
  );
}

class _JoinForm extends ConsumerStatefulWidget {
  final BuildContext opener;
  final String? initialCode;
  const _JoinForm({required this.opener, this.initialCode});

  @override
  ConsumerState<_JoinForm> createState() => _JoinFormState();
}

class _JoinFormState extends ConsumerState<_JoinForm> {
  late final TextEditingController _code = TextEditingController(text: widget.initialCode ?? '');
  bool _joining = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final code = TripInviteCode.extract(data?.text ?? '') ??
        RegExp(r'\b[A-Z0-9]{6}\b').firstMatch((data?.text ?? '').toUpperCase())?.group(0);
    if (code != null) {
      _code.text = code;
      setState(() => _error = null);
    } else if (mounted) {
      showSnack(context, 'No invite code found on the clipboard', error: true);
    }
  }

  Future<void> _scan() async {
    final code = await scanTripQr(context);
    if (code == null || !mounted) return;
    _code.text = code;
    await _join();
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
    final navigator = Navigator.of(context);
    final opener = widget.opener;
    try {
      final trip = await ref.read(tripsProvider.notifier).joinTrip(code);
      if (trip != null) openTripTab(ref, trip.id);
      navigator.pop();
      if (trip != null && opener.mounted) showSnack(opener, "You're in! Welcome to ${trip.name} 🎉");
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
    final codeStyle = TB.h(28).copyWith(letterSpacing: 10);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (canScanQr) ...[
          Material(
            color: const Color(0xFFEFEAFF),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFD5CBF4), width: 1.5),
            ),
            child: InkWell(
              onTap: _joining ? null : _scan,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(color: TB.blue, borderRadius: BorderRadius.circular(13)),
                      child: const Center(child: TbIcon('scan', size: 26, color: Colors.white)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Scan trip QR', style: TB.t(15, weight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text('Opens your camera', style: TB.t(12, color: TB.muted)),
                        ],
                      ),
                    ),
                    const TbIcon('arrow', size: 20, color: TB.blue),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                const Expanded(child: Divider(color: TB.border)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text('OR TYPE THE CODE', style: TB.label(10.5)),
                ),
                const Expanded(child: Divider(color: TB.border)),
              ],
            ),
          ),
        ],
        TextField(
          controller: _code,
          autofocus: !canScanQr,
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
          style: codeStyle,
          decoration: InputDecoration(
            hintText: 'ABC123',
            counterText: '',
            errorText: _error,
            errorMaxLines: 3,
            hintStyle: codeStyle.copyWith(color: TB.faint.withValues(alpha: 0.45)),
            suffixIcon: IconButton(
              tooltip: 'Paste',
              icon: const TbIcon('copy', size: 20, color: TB.muted),
              onPressed: _paste,
            ),
          ),
        ),
        const SizedBox(height: 18),
        TbPrimaryButton(label: 'Join trip', icon: 'users', loading: _joining, onPressed: _join),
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
      ..writeln('2. Sign up, tap "Join trip" and enter code: ${trip.inviteCode}');
  } else {
    buffer.writeln('Open TripBuddy → Join trip → enter code: ${trip.inviteCode}');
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

/// The trip's invite QR and code, with copy and share.
Future<void> showInviteSheet(BuildContext context, TripEntity trip) {
  return showAppSheet(
    context,
    title: 'Invite your crew',
    subtitle: 'Friends scan this QR in TripBuddy (Join trip → Scan trip QR), or type the code.',
    builder: (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: QrTile(
              data: TripInviteCode.qrData(trip.inviteCode),
              size: 230,
              badge: 'JOIN',
              badgeColor: TB.blue,
            ),
          ),
          const SizedBox(height: 18),
          Material(
            color: const Color(0xFFFFF5CA),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE2C96E), width: 1.5),
            ),
            child: InkWell(
              onTap: () => copyToClipboard(sheetContext, trip.inviteCode, label: 'Code'),
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                child: Column(
                  children: [
                    Text('TRIP CODE', style: TB.label(10.5, color: const Color(0xFF8A6A12))),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(trip.inviteCode, style: TB.h(32).copyWith(letterSpacing: 10)),
                    ),
                    const SizedBox(height: 2),
                    Text('Tap to copy', style: TB.t(11.5, color: TB.muted)),
                  ],
                ),
              ),
            ),
          ),
          if (AppConfig.hasDownloadUrl) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TbIcon('check', size: 16, color: TB.green),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    "No app yet? Scanning this with the phone's camera opens the download link.",
                    style: TB.t(12, color: TB.green),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: TbOutlineButton(
                  label: 'Copy invite',
                  icon: 'copy',
                  onPressed: () => copyToClipboard(sheetContext, inviteMessage(trip), label: 'Invite message'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Builder(
                  builder: (buttonContext) => TbPrimaryButton(
                    label: 'Share',
                    icon: 'share',
                    onPressed: () => shareInvite(buttonContext, trip),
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
