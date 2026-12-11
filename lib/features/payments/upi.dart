import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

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

// ───────────────────────────── UPI apps on this phone ─────────────────────────────

/// A UPI app installed on this phone (GPay, PhonePe, Paytm, …).
class UpiApp {
  final String package;
  final String name;
  final Uint8List? icon;
  const UpiApp({required this.package, required this.name, this.icon});
}

enum UpiPayStatus { success, pending, failed, unknown, noApp }

/// Lists the phone's UPI apps and opens one with a filled-in payment (Android).
class UpiLauncher {
  UpiLauncher._();

  static const _channel = MethodChannel('tripbuddy/upi');

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  // Most used apps first; the rest follow by name.
  static const _order = [
    'com.google.android.apps.nbu.paisa.user', // Google Pay
    'com.phonepe.app',
    'net.one97.paytm',
    'in.org.npci.upiapp', // BHIM
    'in.amazon.mShop.android.shopping',
    'com.dreamplug.androidapp', // CRED
  ];

  static Future<List<UpiApp>>? _apps;

  /// UPI apps on this phone, most used first. Empty when there are none.
  static Future<List<UpiApp>> apps() {
    if (!supported) return Future.value(const []);
    return _apps ??= _load();
  }

  static Future<List<UpiApp>> _load() async {
    try {
      final raw = await _channel.invokeListMethod<Map<dynamic, dynamic>>('apps') ?? const [];
      final apps = [
        for (final m in raw)
          if (m['package'] is String)
            UpiApp(
              package: m['package'] as String,
              name: (m['name'] as String?) ?? 'UPI app',
              icon: m['icon'] is Uint8List ? m['icon'] as Uint8List : null,
            ),
      ];
      int rank(UpiApp a) {
        final i = _order.indexOf(a.package);
        return i == -1 ? _order.length : i;
      }

      apps.sort((a, b) {
        final r = rank(a).compareTo(rank(b));
        return r != 0 ? r : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return apps;
    } catch (_) {
      _apps = null; // Try again next time.
      return const [];
    }
  }

  /// Opens [package] (or the phone's app chooser) with the payment [uri] and
  /// waits for the app to close.
  static Future<UpiPayStatus> pay(String uri, {String? package}) async {
    if (!supported) return UpiPayStatus.noApp;
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('pay', {'uri': uri, 'package': package});
      if (res == null) return UpiPayStatus.unknown;
      if (res['noApp'] == true) return UpiPayStatus.noApp;
      return statusOf(res['response'] as String? ?? '');
    } catch (_) {
      return UpiPayStatus.unknown;
    }
  }

  /// Reads the answer UPI apps give back, e.g. "txnId=…&Status=SUCCESS&…".
  static UpiPayStatus statusOf(String response) {
    final match = RegExp(r'status=([a-z]+)', caseSensitive: false).firstMatch(response);
    return switch (match?.group(1)?.toLowerCase()) {
      'success' => UpiPayStatus.success,
      'submitted' || 'pending' => UpiPayStatus.pending,
      'failure' || 'failed' => UpiPayStatus.failed,
      _ => UpiPayStatus.unknown,
    };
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

/// "Pay Alex" card with their UPI QR (amount pre-filled when known). On
/// Android it also lists the phone's UPI apps, so one tap opens GPay,
/// PhonePe, Paytm, … with everything filled in.
///
/// [onMarkPaid] records the payback in the trip once the payer confirms (or
/// automatically when the UPI app reports success). [note] is the payment
/// remark the receiver sees.
Future<void> showUpiPaySheet(
  BuildContext context, {
  required String payeeId,
  required String payeeName,
  required String? upiId,
  double? amount,
  bool isMe = false,
  String note = 'TripBuddy',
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
      note: note,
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
  final String note;
  final Future<void> Function()? onMarkPaid;

  const _PayDialog({
    required this.opener,
    required this.payeeId,
    required this.payeeName,
    required this.upiId,
    required this.amount,
    required this.isMe,
    required this.note,
    required this.onMarkPaid,
  });

  @override
  State<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends State<_PayDialog> {
  bool _saving = false;
  bool _paying = false;
  Future<List<UpiApp>>? _apps;

  bool get _hasUpi => widget.upiId != null && Upi.isValid(widget.upiId!);

  /// Paying someone else from this phone: show the UPI app buttons.
  bool get _showApps => !widget.isMe && _hasUpi && UpiLauncher.supported;

  String get _uri => Upi.payUri(
        upiId: widget.upiId!,
        name: widget.payeeName,
        amount: widget.amount,
        note: widget.note.length > 50 ? widget.note.substring(0, 50) : widget.note,
      );

  @override
  void initState() {
    super.initState();
    if (_showApps) _apps = UpiLauncher.apps();
  }

  /// Opens [app] (or the phone's chooser when null) to pay, then acts on its answer.
  Future<void> _payWith(UpiApp? app) async {
    setState(() => _paying = true);
    final status = await UpiLauncher.pay(_uri, package: app?.package);
    if (!mounted) return;
    setState(() => _paying = false);
    switch (status) {
      case UpiPayStatus.success:
        if (widget.onMarkPaid != null) {
          await _markPaid(success: 'Paid! Everyone can see it now');
        } else {
          showSnack(context, 'Payment successful');
        }
      case UpiPayStatus.pending:
        showSnack(context, 'Payment is pending. Once it goes through, tap "I paid".');
      case UpiPayStatus.failed:
        showSnack(context, "The payment didn't go through. Try again or pick another app.", error: true);
      case UpiPayStatus.noApp:
        showSnack(context, "Couldn't open a UPI app. Copy the UPI ID and pay inside your app.", error: true);
      case UpiPayStatus.unknown:
        // Cancelled, or the app didn't say how it went: "I paid" is right there.
        break;
    }
  }

  Future<void> _markPaid({String success = 'Payment recorded'}) async {
    final action = widget.onMarkPaid;
    if (action == null) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final ok = await runGuarded(context, action, success: success);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) navigator.pop();
  }

  Widget _appButtons() {
    return FutureBuilder<List<UpiApp>>(
      future: _apps,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox(height: 84, child: Center(child: CircularProgressIndicator(color: TB.blue)));
        }
        final apps = snap.data ?? const <UpiApp>[];
        if (apps.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'No UPI app found on this phone. Copy the UPI ID below and pay from any UPI app.',
                textAlign: TextAlign.center,
                style: TB.t(12.5, color: TB.muted),
              ),
              const SizedBox(height: 10),
              TbOutlineButton(label: 'Try opening a UPI app', icon: 'wallet', onPressed: () => _payWith(null)),
            ],
          );
        }
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 12,
          children: [
            for (final app in apps) _UpiAppTile(app: app, onTap: _paying || _saving ? null : () => _payWith(app)),
          ],
        );
      },
    );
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
              if (_showApps) ...[
                Text('PAY WITH', textAlign: TextAlign.center, style: TB.label(10.5, color: TB.muted)),
                const SizedBox(height: 10),
                _appButtons(),
                const SizedBox(height: 8),
                Text(
                  'Tap an app: the UPI ID and amount are filled in for you.',
                  textAlign: TextAlign.center,
                  style: TB.t(11.5, color: TB.faint),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(child: Divider(color: TB.border)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text('or scan from another phone', style: TB.t(11.5, color: TB.faint)),
                    ),
                    const Expanded(child: Divider(color: TB.border)),
                  ],
                ),
                const SizedBox(height: 14),
                Center(child: UpiQrCode(data: _uri, size: 160)),
              ] else ...[
                Center(child: UpiQrCode(data: _uri)),
                const SizedBox(height: 16),
                Text(
                  widget.isMe ? 'Friends scan this with any UPI app to pay you' : 'Scan with any UPI app to pay securely',
                  textAlign: TextAlign.center,
                  style: TB.t(12, color: TB.muted),
                ),
              ],
              const SizedBox(height: 18),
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
                  _showApps
                      ? 'If the app doesn\'t record it by itself, tap "I paid" after paying. '
                          'If an app blocks the payment, copy the UPI ID and pay inside that app.'
                      : 'After paying, tap "I paid" so everyone sees the balance update.',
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

/// One UPI app button in the pay card: the app's own icon and name.
class _UpiAppTile extends StatelessWidget {
  final UpiApp app;
  final VoidCallback? onTap;
  const _UpiAppTile({required this.app, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Pay with ${app.name}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 76,
          child: Opacity(
            opacity: onTap == null ? 0.5 : 1,
            child: Column(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: TB.border, width: 1.5),
                    boxShadow: const [BoxShadow(color: TB.cardShadow, offset: Offset(0, 3))],
                  ),
                  child: app.icon != null
                      ? Image.memory(app.icon!, gaplessPlayback: true)
                      : const Center(child: TbIcon('wallet', size: 24, color: TB.blue)),
                ),
                const SizedBox(height: 6),
                // One line, shrunk to fit, so names never break mid-word.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(app.name, maxLines: 1, style: TB.t(11, weight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
