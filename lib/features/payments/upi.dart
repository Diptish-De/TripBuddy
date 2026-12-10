import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/design/tb.dart';
import '../../core/utils/errors.dart';
import '../../core/utils/ui.dart';
import '../../core/widgets/qr_tile.dart';
import '../../core/widgets/user_avatar.dart';
import '../auth/presentation/providers/auth_provider.dart';

/// UPI helpers: validating IDs, reading them from QR codes, building pay links.
class Upi {
  Upi._();

  static final _vpa = RegExp(r'^[A-Za-z0-9._-]{2,256}@[A-Za-z][A-Za-z0-9.-]{1,63}$');

  static bool isValid(String value) => _vpa.hasMatch(value.trim());

  /// Pulls a UPI ID out of a bare ID ("name@okaxis") or a scanned UPI QR
  /// ("upi://pay?pa=name@okaxis&pn=…"). Returns null when there isn't one.
  static String? extract(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    if (isValid(text)) return text.toLowerCase();
    final lower = text.toLowerCase();
    if (lower.startsWith('upi:')) {
      final uri = Uri.tryParse(text);
      final pa = uri?.queryParameters['pa'] ?? uri?.queryParameters['PA'];
      if (pa != null && isValid(pa)) return pa.trim().toLowerCase();
    }
    final match = RegExp(r'pa=([^&\s]+)', caseSensitive: false).firstMatch(text);
    if (match != null) {
      final pa = Uri.decodeComponent(match.group(1)!);
      if (isValid(pa)) return pa.toLowerCase();
    }
    return null;
  }

  /// A standard UPI payment link; any UPI app understands it (and its QR).
  static String payUri({required String upiId, required String name, double? amount, String? note}) {
    final params = <String, String>{
      'pa': upiId.trim(),
      'pn': name.trim().isEmpty ? 'TripBuddy friend' : name.trim(),
      if (amount != null && amount > 0) 'am': amount.toStringAsFixed(2),
      'cu': 'INR',
      if (note != null && note.trim().isNotEmpty) 'tn': note.trim(),
    };
    final query = params.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
    return 'upi://pay?$query';
  }

  /// Opens the phone's UPI app (GPay, PhonePe, Paytm, …). Returns false if none.
  static Future<bool> openApp(String uri) async {
    if (kIsWeb) return false;
    try {
      return await launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Reads the UPI ID from a picked QR screenshot. Phones only.
  static Future<String?> fromQrImage(String path) async {
    final controller = MobileScannerController(autoStart: false, formats: const [BarcodeFormat.qrCode]);
    try {
      final capture = await controller.analyzeImage(path, formats: const [BarcodeFormat.qrCode]);
      for (final code in capture?.barcodes ?? const <Barcode>[]) {
        final id = extract(code.rawValue ?? '');
        if (id != null) return id;
      }
      return null;
    } finally {
      await controller.dispose();
    }
  }
}

// ───────────────────────────── QR code tile ─────────────────────────────

/// The design's QR block: white frame, soft shadow, purple "UPI" badge.
class UpiQrCode extends StatelessWidget {
  final String data;
  final double size;
  const UpiQrCode({super.key, required this.data, this.size = 210});

  @override
  Widget build(BuildContext context) => QrTile(data: data, size: size, badge: 'UPI');
}

// ───────────────────────────── Pay someone ─────────────────────────────

/// "Pay Alex" card with their UPI QR (amount pre-filled when known).
///
/// [onMarkPaid] records the payback in the trip once the payer confirms.
Future<void> showUpiPaySheet(
  BuildContext context, {
  required String payeeId,
  required String payeeName,
  required String? upiId,
  double? amount,
  bool isMe = false,
  Future<void> Function()? onMarkPaid,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0x7C111A2D),
    builder: (_) => _PayDialog(
      opener: context,
      payeeId: payeeId,
      payeeName: payeeName,
      upiId: upiId,
      amount: amount,
      isMe: isMe,
      onMarkPaid: onMarkPaid,
    ),
  );
}

class _PayDialog extends StatefulWidget {
  final BuildContext opener;
  final String payeeId;
  final String payeeName;
  final String? upiId;
  final double? amount;
  final bool isMe;
  final Future<void> Function()? onMarkPaid;

  const _PayDialog({
    required this.opener,
    required this.payeeId,
    required this.payeeName,
    required this.upiId,
    required this.amount,
    required this.isMe,
    required this.onMarkPaid,
  });

  @override
  State<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends State<_PayDialog> {
  bool _saving = false;

  bool get _hasUpi => widget.upiId != null && Upi.isValid(widget.upiId!);

  String get _uri => Upi.payUri(
        upiId: widget.upiId!,
        name: widget.payeeName,
        amount: widget.amount,
        note: 'TripBuddy',
      );

  Future<void> _openApp() async {
    final ok = await Upi.openApp(_uri);
    if (!ok && mounted) {
      showSnack(context, 'No UPI app opened. Copy the UPI ID and pay from your UPI app.', error: true);
    }
  }

  Future<void> _markPaid() async {
    final action = widget.onMarkPaid;
    if (action == null) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final ok = await runGuarded(context, action, success: 'Payment recorded');
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final first = widget.payeeName.trim().split(RegExp(r'\s+')).first;
    final amount = widget.amount;
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(color: const Color(0xFFD6D9E1), borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                UserAvatar(name: widget.payeeName, seed: widget.payeeId, size: 40, borderColor: Colors.white),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isMe ? 'Your UPI QR' : 'Pay ${widget.payeeName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TB.h(19),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _hasUpi ? widget.upiId! : 'No UPI ID added yet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TB.t(12, color: TB.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (_hasUpi) ...[
              if (amount != null && amount > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Center(child: Text(TB.money(amount), style: TB.h(30))),
                ),
              Center(child: UpiQrCode(data: _uri)),
              const SizedBox(height: 16),
              Text(
                widget.isMe ? 'Friends scan this with any UPI app to pay you' : 'Scan with any UPI app to pay securely',
                textAlign: TextAlign.center,
                style: TB.t(12, color: TB.muted),
              ),
              const SizedBox(height: 18),
              if (!widget.isMe && !kIsWeb) ...[
                TbPrimaryButton(
                  label: amount != null && amount > 0 ? 'Pay ${TB.money(amount)} in UPI app' : 'Open UPI app',
                  icon: 'wallet',
                  onPressed: _openApp,
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: TbOutlineButton(
                      label: 'Copy UPI ID',
                      icon: 'copy',
                      onPressed: () => copyToClipboard(context, widget.upiId!, label: 'UPI ID'),
                    ),
                  ),
                  if (widget.onMarkPaid != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: TbOutlineButton(
                        label: _saving ? 'Saving…' : 'I paid',
                        icon: 'check',
                        foreground: TB.green,
                        onPressed: _saving ? null : _markPaid,
                      ),
                    ),
                  ],
                ],
              ),
              if (widget.onMarkPaid != null) ...[
                const SizedBox(height: 10),
                Text(
                  'After paying, tap "I paid" so everyone sees the balance update.',
                  textAlign: TextAlign.center,
                  style: TB.t(11.5, color: TB.faint),
                ),
              ],
            ] else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: const Color(0xFFF7F3FF), borderRadius: BorderRadius.circular(14)),
                child: Column(
                  children: [
                    const TbIconBox('qr', tone: TbTone.blue, size: 46),
                    const SizedBox(height: 10),
                    Text(
                      widget.isMe
                          ? 'Add your UPI QR so friends can pay you back in one scan.'
                          : '$first hasn\'t added a UPI QR yet. Ask them to add it in Profile → UPI payments.',
                      textAlign: TextAlign.center,
                      style: TB.t(13, color: TB.navy),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (widget.isMe)
                TbPrimaryButton(
                  label: 'Add my UPI QR',
                  icon: 'qr',
                  onPressed: () {
                    Navigator.pop(context);
                    if (widget.opener.mounted) showUpiSetupSheet(widget.opener);
                  },
                )
              else if (widget.onMarkPaid != null) ...[
                TbOutlineButton(
                  label: _saving ? 'Saving…' : 'I paid another way',
                  icon: 'check',
                  foreground: TB.green,
                  onPressed: _saving ? null : _markPaid,
                ),
              ],
            ],
            const SizedBox(height: 10),
            TbPrimaryButton(
              label: 'Done',
              color: TB.navy,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Set up my UPI ─────────────────────────────

Future<void> showUpiSetupSheet(BuildContext context) {
  return showAppSheet(
    context,
    title: 'Your UPI QR',
    subtitle: 'Friends use it to pay you back for shared bills. TripBuddy never handles the money.',
    builder: (_) => const _UpiSetupForm(),
  );
}

class _UpiSetupForm extends ConsumerStatefulWidget {
  const _UpiSetupForm();

  @override
  ConsumerState<_UpiSetupForm> createState() => _UpiSetupFormState();
}

class _UpiSetupFormState extends ConsumerState<_UpiSetupForm> {
  late final TextEditingController _id;
  bool _reading = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _id = TextEditingController(text: ref.read(authProvider).user?.upiId ?? '');
    _id.addListener(() => setState(() => _error = null));
  }

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  Future<void> _pickQr() async {
    setState(() {
      _reading = true;
      _error = null;
    });
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (image == null) return;
      final id = await Upi.fromQrImage(image.path);
      if (!mounted) return;
      if (id == null) {
        setState(() => _error = "Couldn't read a UPI QR from that picture. Try a clearer screenshot, or type your UPI ID.");
      } else {
        _id.text = id;
        showSnack(context, 'Found $id');
      }
    } catch (e) {
      if (mounted) setState(() => _error = "Couldn't open that picture. Type your UPI ID instead.");
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final id = Upi.extract(data?.text ?? '');
    if (id != null) {
      _id.text = id;
    } else if (mounted) {
      showSnack(context, 'No UPI ID found on the clipboard', error: true);
    }
  }

  Future<void> _save({bool remove = false}) async {
    final value = remove ? null : Upi.extract(_id.text);
    if (!remove && value == null) {
      setState(() => _error = 'Enter a UPI ID like name@okaxis');
      return;
    }
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    try {
      await ref.read(authProvider.notifier).updateUpiId(value);
      navigator.pop();
      if (mounted) showSnack(context, remove ? 'UPI QR removed' : 'UPI QR saved — friends can pay you now');
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final preview = Upi.extract(_id.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!kIsWeb) ...[
          TbCard(
            onTap: _reading ? null : _pickQr,
            padding: const EdgeInsets.all(14),
            radius: 14,
            shadow: false,
            child: Row(
              children: [
                const TbIconBox('image', tone: TbTone.blue, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Upload your QR screenshot', style: TB.t(14, weight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                        'From GPay, PhonePe, Paytm or your bank app',
                        style: TB.t(12, color: TB.muted),
                      ),
                    ],
                  ),
                ),
                if (_reading)
                  const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  const TbIcon('arrow', size: 18, color: TB.faint),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(child: Divider(color: TB.border)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('or type it', style: TB.t(12, color: TB.faint)),
              ),
              const Expanded(child: Divider(color: TB.border)),
            ],
          ),
          const SizedBox(height: 12),
        ],
        const FieldLabel('UPI ID'),
        TextField(
          controller: _id,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
            hintText: 'yourname@okaxis',
            errorText: _error,
            errorMaxLines: 3,
            suffixIcon: IconButton(
              tooltip: 'Paste',
              icon: const Icon(Icons.content_paste_rounded, size: 20),
              onPressed: _paste,
            ),
          ),
        ),
        if (preview != null) ...[
          const SizedBox(height: 18),
          Center(
            child: UpiQrCode(
              data: Upi.payUri(upiId: preview, name: user?.displayName ?? ''),
              size: 170,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'This is the QR your friends will scan',
            textAlign: TextAlign.center,
            style: TB.t(12, color: TB.muted),
          ),
        ],
        const SizedBox(height: 20),
        TbPrimaryButton(label: 'Save UPI QR', icon: 'check', loading: _saving, onPressed: () => _save()),
        if (user?.hasUpi == true) ...[
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _saving ? null : () => _save(remove: true),
              child: Text('Remove my UPI QR', style: TB.t(13, color: TB.red, weight: FontWeight.w600)),
            ),
          ),
        ],
      ],
    );
  }
}
