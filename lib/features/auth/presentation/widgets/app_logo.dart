import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The TripBuddy app icon (suitcase buddy on purple).
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.22),
        boxShadow: [BoxShadow(color: const Color(0xFF4437A8), offset: Offset(0, size * 0.06))],
      ),
      child: SvgPicture.asset('assets/branding/logo.svg', width: size, height: size),
    );
  }
}
