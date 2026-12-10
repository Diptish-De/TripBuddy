import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// Gradient rounded-square logo with a plane glyph.
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: AppColors.primaryGradient,
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryPurple.withValues(alpha: 0.35),
            blurRadius: size * 0.35,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: Transform.rotate(
        angle: 0.785398, // 45°
        child: Icon(Icons.flight_rounded, color: Colors.white, size: size * 0.55),
      ),
    );
  }
}
