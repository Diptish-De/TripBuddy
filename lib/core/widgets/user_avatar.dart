import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_palette.dart';
import '../utils/formatters.dart';

/// Circle with a person's initials on a color derived from their id.
class UserAvatar extends StatelessWidget {
  final String name;
  final String? seed;
  final double size;
  final Color? borderColor;

  const UserAvatar({
    super.key,
    required this.name,
    this.seed,
    this.size = 36,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = AppColors.avatarColor(seed ?? name);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [color, Color.lerp(color, Colors.white, 0.25)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: borderColor != null ? Border.all(color: borderColor!, width: 2) : null,
      ),
      alignment: Alignment.center,
      child: Text(
        AppFormatters.initials(name),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.38,
          height: 1,
        ),
      ),
    );
  }
}

class AvatarInfo {
  final String id;
  final String name;
  const AvatarInfo({required this.id, required this.name});
}

/// Overlapping row of avatars with a "+N" chip.
class AvatarStack extends StatelessWidget {
  final List<AvatarInfo> people;
  final double size;
  final int maxVisible;
  final Color? ringColor;

  const AvatarStack({
    super.key,
    required this.people,
    this.size = 30,
    this.maxVisible = 4,
    this.ringColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ring = ringColor ?? p.surface;
    final visible = people.take(maxVisible).toList();
    final remaining = people.length - visible.length;
    final step = size * 0.68;
    final count = visible.length + (remaining > 0 ? 1 : 0);
    if (count == 0) return SizedBox(height: size);

    return SizedBox(
      height: size,
      width: step * (count - 1) + size,
      child: Stack(
        children: [
          for (var i = 0; i < visible.length; i++)
            Positioned(
              left: i * step,
              child: UserAvatar(
                name: visible[i].name,
                seed: visible[i].id,
                size: size,
                borderColor: ring,
              ),
            ),
          if (remaining > 0)
            Positioned(
              left: visible.length * step,
              child: Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.surfaceHigh,
                  border: Border.all(color: ring, width: 2),
                ),
                child: Text(
                  '+$remaining',
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: size * 0.34,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
