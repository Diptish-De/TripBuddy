import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../widgets/app_logo.dart';

/// Shown briefly while the saved session is restored.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 92)
                .animate()
                .scale(begin: const Offset(0.6, 0.6), duration: 600.ms, curve: Curves.elasticOut)
                .fadeIn(duration: 300.ms),
            const SizedBox(height: 24),
            ShaderMask(
              shaderCallback: (bounds) => AppColors.primaryGradient.createShader(bounds),
              child: Text(
                'TripBuddy',
                style: AppTypography.displayMedium.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
              ),
            ).animate(delay: 150.ms).fadeIn(duration: 400.ms).slideY(begin: 0.3, end: 0),
            const SizedBox(height: 6),
            Text(
              'Travel better, together',
              style: AppTypography.bodyLarge.copyWith(color: p.textSecondary, letterSpacing: 0.5),
            ).animate(delay: 300.ms).fadeIn(duration: 400.ms),
          ],
        ),
      ),
    );
  }
}
