import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/tb.dart';
import '../../../../core/router/app_router.dart';
import '../widgets/app_logo.dart';

/// Short start-up animation (about a second) while the saved session loads.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1150), () {
      if (mounted) ref.read(splashDoneProvider.notifier).state = true;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TB.bg,
      body: TbDotted(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLogo(size: 112)
                  .animate()
                  .scale(begin: const Offset(0.4, 0.4), duration: 650.ms, curve: Curves.elasticOut)
                  .rotate(begin: -0.06, end: 0, duration: 650.ms, curve: Curves.easeOutBack)
                  .fadeIn(duration: 200.ms)
                  .then(delay: 80.ms)
                  .shimmer(duration: 500.ms, color: Colors.white.withValues(alpha: 0.35)),
              const SizedBox(height: 22),
              Text.rich(
                const TextSpan(children: [
                  TextSpan(text: 'Trip'),
                  TextSpan(text: 'Buddy', style: TextStyle(color: TB.blue)),
                ]),
                style: TB.h(36),
              ).animate(delay: 180.ms).fadeIn(duration: 300.ms).slideY(begin: 0.4, end: 0, curve: Curves.easeOutCubic),
              const SizedBox(height: 6),
              Text(
                'Travel better, together',
                style: TB.t(14, color: TB.muted, weight: FontWeight.w600),
              ).animate(delay: 320.ms).fadeIn(duration: 300.ms),
              const SizedBox(height: 26),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: [TB.coral, TB.sun, const Color(0xFF58C9A5)][i],
                        shape: BoxShape.circle,
                      ),
                    )
                        .animate(delay: (380 + i * 90).ms, onPlay: (c) => c.repeat(reverse: true))
                        .moveY(begin: 0, end: -7, duration: 300.ms, curve: Curves.easeOut),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
