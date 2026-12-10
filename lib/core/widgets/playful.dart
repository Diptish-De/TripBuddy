import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_palette.dart';
import '../theme/app_typography.dart';

/// Card from the Figma design: soft ink border and a solid offset shadow.
///
/// [sticker] gives the bolder variant (thick ink outline and a diagonal
/// ink shadow) used for hero elements like the travel-buddy banner.
class PlayCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  final Gradient? gradient;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final bool sticker;
  final double shadowDepth;
  final Clip clipBehavior;

  const PlayCard({
    super.key,
    required this.child,
    this.color,
    this.gradient,
    this.padding = const EdgeInsets.all(16),
    this.radius = 18,
    this.onTap,
    this.sticker = false,
    this.shadowDepth = 5,
    this.clipBehavior = Clip.none,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final borderRadius = BorderRadius.circular(radius);
    final Widget content = Padding(padding: padding, child: child);

    return Container(
      clipBehavior: clipBehavior,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? p.surface) : null,
        gradient: gradient,
        borderRadius: borderRadius,
        border: Border.all(
          color: sticker ? p.ink : p.cardBorder,
          width: sticker ? 2 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: sticker ? p.ink : p.shadow,
            offset: sticker ? Offset(shadowDepth - 1, shadowDepth) : Offset(0, shadowDepth),
          ),
        ],
      ),
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap, borderRadius: borderRadius, child: content),
            ),
    );
  }
}

/// Rounded pastel square with an icon (the design's `.icon-box`).
class IconBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color? background;
  final double size;

  const IconBox({super.key, required this.icon, required this.color, this.background, this.size = 38});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: p.isDark ? 0.22 : 0.14),
        borderRadius: BorderRadius.circular(size * 0.29),
      ),
      child: Icon(icon, size: size * 0.52, color: color),
    );
  }
}

/// Small coral uppercase label above section titles.
class Eyebrow extends StatelessWidget {
  final String text;
  final Color? color;
  const Eyebrow(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.overline.copyWith(color: color ?? AppColors.eyebrow),
    );
  }
}

/// Section header: optional eyebrow, chunky title and an optional pill action.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? eyebrow;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool sparkle;

  const SectionHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.actionLabel,
    this.onAction,
    this.sparkle = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[Eyebrow(eyebrow!), const SizedBox(height: 4)],
              Text.rich(
                TextSpan(
                  text: title,
                  children: [
                    if (sparkle)
                      const TextSpan(text: ' ✦', style: TextStyle(color: AppColors.coral)),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.headlineSmall.copyWith(color: p.textPrimary, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(width: 10),
          PillButton(label: actionLabel!, onPressed: onAction!),
        ],
      ],
    );
  }
}

/// White rounded pill with a soft border and a tiny offset shadow.
class PillButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  const PillButton({super.key, required this.label, required this.onPressed, this.icon});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final border = p.isDark ? p.border : const Color(0xFFD8CCE3);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(100),
        boxShadow: [BoxShadow(color: border, offset: const Offset(0, 2))],
      ),
      child: Material(
        color: p.surface,
        shape: StadiumBorder(side: BorderSide(color: border, width: 1.5)),
        child: InkWell(
          onTap: onPressed,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 15, color: p.brand), const SizedBox(width: 4)],
                Text(
                  label,
                  style: AppTypography.labelSmall.copyWith(color: p.brand, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiny rounded label such as UPCOMING or BOOKED.
class TagPill extends StatelessWidget {
  final String text;
  final Color background;
  final Color foreground;
  final IconData? icon;

  const TagPill({
    super.key,
    required this.text,
    this.background = AppColors.sun,
    this.foreground = const Color(0xFF493B18),
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(100)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: foreground), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              text.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.overline.copyWith(color: foreground, fontSize: 9.5, letterSpacing: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cream page background with the design's faint dot grid.
class DottedBackground extends StatelessWidget {
  final Widget child;
  const DottedBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ColoredBox(
      color: p.background,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(painter: _DotsPainter(p.dots), isComplex: true)),
          ),
          child,
        ],
      ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  final Color color;
  const _DotsPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const gap = 18.0;
    for (var y = gap / 2; y < size.height; y += gap) {
      for (var x = gap / 2; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color;
}
