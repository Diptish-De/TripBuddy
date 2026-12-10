import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/design/tb.dart';
import '../../../../core/utils/ui.dart';

/// What a trip invite QR holds, and how to read a code back out of it.
class TripInviteCode {
  TripInviteCode._();

  /// With a download link, the QR opens it in any camera app (so friends
  /// without TripBuddy can install it); the `#join=` part never reaches the
  /// server. TripBuddy's own scanner reads the code from it.
  static String qrData(String code) =>
      AppConfig.hasDownloadUrl ? '${AppConfig.appDownloadUrl.trim()}#join=$code' : 'tripbuddy:join:$code';

  static final _joinParam = RegExp(r'join[=:/]([A-Za-z0-9]{6})(?![A-Za-z0-9])', caseSensitive: false);
  static final _bare = RegExp(r'^[A-Za-z0-9]{6}$');
  static final _inMessage = RegExp(r'code:?\s*([A-Za-z0-9]{6})(?![A-Za-z0-9])', caseSensitive: false);

  /// The 6-character code from a scanned QR, a link or an invite message.
  static String? extract(String raw) {
    final text = raw.trim();
    final match = _joinParam.firstMatch(text) ?? _inMessage.firstMatch(text);
    if (match != null) return match.group(1)!.toUpperCase();
    if (_bare.hasMatch(text)) return text.toUpperCase();
    return null;
  }
}

/// Camera can be used to scan invite QRs on phones (not on the website).
bool get canScanQr => !kIsWeb;

/// Full-screen camera that returns the invite code from a trip QR.
Future<String?> scanTripQr(BuildContext context) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ScanJoinScreen()),
  );
}

class ScanJoinScreen extends StatefulWidget {
  const ScanJoinScreen({super.key});

  @override
  State<ScanJoinScreen> createState() => _ScanJoinScreenState();
}

class _ScanJoinScreenState extends State<ScanJoinScreen> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _done = false;
  bool _torch = false;
  DateTime _lastWarning = DateTime(2000);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handle(Iterable<Barcode> barcodes) {
    if (_done) return;
    for (final b in barcodes) {
      final code = TripInviteCode.extract(b.rawValue ?? '');
      if (code != null) {
        _done = true;
        Navigator.of(context).pop(code);
        return;
      }
    }
    // A QR that isn't a TripBuddy invite (e.g. a UPI QR): say so, but not every frame.
    if (barcodes.isNotEmpty && DateTime.now().difference(_lastWarning) > const Duration(seconds: 3)) {
      _lastWarning = DateTime.now();
      showSnack(context, "That isn't a TripBuddy trip QR", error: true);
    }
  }

  Future<void> _fromPhoto() async {
    final image = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (image == null || !mounted) return;
    try {
      final capture = await _controller.analyzeImage(image.path, formats: const [BarcodeFormat.qrCode]);
      if (!mounted) return;
      final barcodes = capture?.barcodes ?? const <Barcode>[];
      if (barcodes.isEmpty) {
        showSnack(context, 'No QR code found in that photo', error: true);
        return;
      }
      _lastWarning = DateTime(2000);
      _handle(barcodes);
    } catch (_) {
      if (mounted) showSnack(context, "Couldn't read that photo", error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) => _handle(capture.barcodes),
            errorBuilder: (context, error) => _CameraError(
              denied: error.errorCode == MobileScannerErrorCode.permissionDenied,
            ),
          ),
          // Dimmed surround with a clear square in the middle.
          IgnorePointer(
            child: LayoutBuilder(
              builder: (context, c) {
                final side = (c.maxWidth * 0.68).clamp(200.0, 320.0);
                return Center(
                  child: Container(
                    width: side,
                    height: side,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: TB.sun, width: 4),
                      boxShadow: const [BoxShadow(color: Color(0x99000000), spreadRadius: 2000)],
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      TbRoundButton(
                        icon: 'close',
                        tooltip: 'Close',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Scan trip QR', style: TB.h(20, color: Colors.white))),
                      TbRoundButton(
                        icon: 'image',
                        tooltip: 'Pick a photo of the QR',
                        onTap: _fromPhoto,
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xCC282741),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      'Point the camera at the QR on your friend’s phone (Trip → Invite).',
                      textAlign: TextAlign.center,
                      style: TB.t(13.5, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Material(
                        color: _torch ? TB.sun : Colors.white,
                        shape: const StadiumBorder(),
                        child: InkWell(
                          customBorder: const StadiumBorder(),
                          onTap: () async {
                            try {
                              await _controller.toggleTorch();
                              if (mounted) setState(() => _torch = !_torch);
                            } catch (_) {}
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                            child: Text(
                              _torch ? 'Flash on' : 'Flash off',
                              style: TB.t(13, weight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  final bool denied;
  const _CameraError({required this.denied});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: TB.navy,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('📷', style: TextStyle(fontSize: 44)),
              const SizedBox(height: 12),
              Text(
                denied ? 'Camera permission needed' : "Couldn't start the camera",
                textAlign: TextAlign.center,
                style: TB.h(20, color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                denied
                    ? 'Allow camera access for TripBuddy in your phone settings, or pick a photo of the QR, or type the code.'
                    : 'Pick a photo of the QR instead, or type the code.',
                textAlign: TextAlign.center,
                style: TB.t(13.5, color: const Color(0xFFD9D6E8)),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: 220,
                child: TbPrimaryButton(label: 'Type the code', onPressed: () => Navigator.of(context).pop()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
