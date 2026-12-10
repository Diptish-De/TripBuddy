// Renders the Android launcher icons + splash logo from the same gradient and
// plane glyph as the in-app AppLogo widget.
//
// Run from the project root:  flutter test tool/generate_icons.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trip_buddy/core/theme/app_colors.dart';

const _res = 'android/app/src/main/res';
const _densities = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};

Future<void> _writePng(String path, int px, void Function(Canvas canvas, double size) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder), px.toDouble());
  final image = await recorder.endRecording().toImage(px, px);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void _plane(Canvas canvas, double size, double glyphFraction) {
  final painter = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(Icons.flight_rounded.codePoint),
      style: TextStyle(
        fontFamily: Icons.flight_rounded.fontFamily,
        fontSize: size * glyphFraction,
        height: 1,
        color: Colors.white,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  canvas
    ..save()
    ..translate(size / 2, size / 2)
    ..rotate(math.pi / 4);
  painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
  canvas.restore();
}

void _gradient(Canvas canvas, Rect rect, {double radius = 0}) {
  final paint = Paint()..shader = AppColors.primaryGradient.createShader(rect);
  canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)), paint);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('generate launcher icons', () async {
    final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
    final fontFile = File('$flutterRoot/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    expect(fontFile.existsSync(), isTrue, reason: 'Material icons font not found at ${fontFile.path}');
    final loader = FontLoader(Icons.flight_rounded.fontFamily!)
      ..addFont(Future.value(ByteData.sublistView(fontFile.readAsBytesSync())));
    await loader.load();

    for (final entry in _densities.entries) {
      final dir = '$_res/mipmap-${entry.key}';
      final d = entry.value;

      // Legacy icon (Android 7 and older): rounded gradient square.
      await _writePng('$dir/ic_launcher.png', (48 * d).round(), (c, s) {
        final inset = s * 0.06;
        _gradient(c, Rect.fromLTWH(inset, inset, s - inset * 2, s - inset * 2), radius: s * 0.24);
        _plane(c, s, 0.52);
      });

      // Adaptive icon layers (108dp canvas, 66dp safe zone).
      await _writePng('$dir/ic_launcher_background.png', (108 * d).round(), (c, s) {
        _gradient(c, Offset.zero & Size(s, s));
      });
      await _writePng('$dir/ic_launcher_foreground.png', (108 * d).round(), (c, s) => _plane(c, s, 0.46));

      // Splash logo, same size as the Flutter splash screen's logo (92dp).
      await _writePng('$dir/launch_logo.png', (92 * d).round(), (c, s) {
        _gradient(c, Offset.zero & Size(s, s), radius: s * 0.28);
        _plane(c, s, 0.55);
      });
    }

    File('$_res/mipmap-anydpi-v26/ic_launcher.xml')
      ..createSync(recursive: true)
      ..writeAsStringSync('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
''');
  });
}
