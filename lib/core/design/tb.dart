import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

/// TripBuddy design kit, taken from the Figma design (light theme only).
///
/// Sizes follow the design's CSS, nudged up a little so text stays readable
/// on real phones.
class TB {
  TB._();

  // ── Colors ──
  static const blue = Color(0xFF6657E8);
  static const blueDark = Color(0xFF4739AE);
  static const navy = Color(0xFF282741);
  static const bg = Color(0xFFFFF9F2);
  static const muted = Color(0xFF746F82);
  static const faint = Color(0xFF929AAA);
  static const border = Color(0xFFE7E0F0);
  static const cardBorder = Color(0x2E3A3654);
  static const cardShadow = Color(0xFFDCD3EA);
  static const green = Color(0xFF259B78);
  static const red = Color(0xFFE5484D);
  static const coral = Color(0xFFFF8D73);
  static const eyebrow = Color(0xFFEF775F);
  static const sun = Color(0xFFFFD166);
  static const butter = Color(0xFFFFF4A8);
  static const ink = Color(0xFF353149);
  static const lavender = Color(0xFFEFEAFF);
  static const mintTile = Color(0xFFDFF7F0);
  static const peachTile = Color(0xFFFFE8E2);
  static const inputFill = Color(0xFFFAFBFC);
  static const softGrey = Color(0xFFF1F3F7);

  // ── Text ──
  static TextStyle h(double size, {Color color = navy, FontWeight weight = FontWeight.w900}) => GoogleFonts.nunito(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.2,
        letterSpacing: size >= 20 ? -0.4 : -0.1,
      );

  static TextStyle t(double size, {Color color = navy, FontWeight weight = FontWeight.w500, double? height}) =>
      GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color, height: height ?? 1.35);

  /// Small uppercase label (eyebrows, pills, date labels).
  static TextStyle label(double size, {Color color = faint, double spacing = 1.3}) => GoogleFonts.inter(
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: color,
        letterSpacing: spacing,
        height: 1.2,
      );

  /// Indian rupees, e.g. ₹18,400 or ₹2,180.50.
  static String money(double value, {bool sign = false}) {
    final negative = value < 0;
    final abs = value.abs();
    final whole = abs.truncate();
    final paise = ((abs - whole) * 100).round();
    final digits = whole.toString();
    final buffer = StringBuffer();
    // Indian grouping: last 3 digits, then pairs.
    if (digits.length <= 3) {
      buffer.write(digits);
    } else {
      final head = digits.substring(0, digits.length - 3);
      final tail = digits.substring(digits.length - 3);
      for (var i = 0; i < head.length; i++) {
        buffer.write(head[i]);
        final remaining = head.length - i - 1;
        if (remaining > 0 && remaining % 2 == 0) buffer.write(',');
      }
      buffer.write(',$tail');
    }
    final fraction = paise == 0 || paise == 100 ? '' : '.${paise.toString().padLeft(2, '0')}';
    final prefix = negative ? '−' : (sign && value > 0 ? '+' : '');
    return '$prefix₹$buffer$fraction';
  }
}

// ─────────────────────────────── Icons ───────────────────────────────

/// The design's line icons (24×24, 1.8 stroke).
class TbIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;
  const TbIcon(this.name, {super.key, this.size = 20, this.color});

  static const _paths = <String, String>{
    'home': '<path d="m3 10 9-7 9 7"/><path d="M5 9v11h14V9M9 20v-6h6v6"/>',
    'trips':
        '<path d="M5 7h14a2 2 0 0 1 2 2v9H3V9a2 2 0 0 1 2-2Z"/><path d="M8 7V5a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2M3 13h18M8 13v2m8-2v2"/>',
    'wallet':
        '<path d="M4 5h14a2 2 0 0 1 2 2v12H4a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2Z"/><path d="M16 11h5v5h-5a2.5 2.5 0 0 1 0-5Z"/>',
    'bell': '<path d="M18 8a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9M10 21h4"/>',
    'user': '<circle cx="12" cy="8" r="4"/><path d="M4 21c.7-4 3.3-6 8-6s7.3 2 8 6"/>',
    'plus': '<path d="M12 5v14M5 12h14"/>',
    'arrow': '<path d="m9 18 6-6-6-6"/>',
    'calendar': '<rect x="3" y="5" width="18" height="16" rx="3"/><path d="M7 3v4m10-4v4M3 10h18"/>',
    'pin': '<path d="M20 10c0 5-8 11-8 11S4 15 4 10a8 8 0 1 1 16 0Z"/><circle cx="12" cy="10" r="2.5"/>',
    'check': '<path d="m5 12 4 4L19 6"/>',
    'users':
        '<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M17 11a4 4 0 0 0 0-8m5 18v-2a4 4 0 0 0-3-3.9"/>',
    'message': '<path d="M21 15a4 4 0 0 1-4 4H8l-5 3V7a4 4 0 0 1 4-4h10a4 4 0 0 1 4 4Z"/>',
    'bag': '<path d="M5 8h14l1 13H4L5 8Z"/><path d="M9 8V6a3 3 0 0 1 6 0v2"/>',
    'vote': '<rect x="3" y="10" width="18" height="11" rx="2"/><path d="m8 10 4-7 4 7M8 16h8"/>',
    'gear':
        '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.9l.1.1-2.8 2.8-.1-.1a1.7 1.7 0 0 0-1.9-.3 1.7 1.7 0 0 0-1 1.6v.2h-4V21a1.7 1.7 0 0 0-1-1.6 1.7 1.7 0 0 0-1.9.3l-.1.1L4.2 17l.1-.1a1.7 1.7 0 0 0 .3-1.9A1.7 1.7 0 0 0 3 14H2.8v-4H3a1.7 1.7 0 0 0 1.6-1 1.7 1.7 0 0 0-.3-1.9L4.2 7 7 4.2l.1.1A1.7 1.7 0 0 0 9 4.6 1.7 1.7 0 0 0 10 3V2.8h4V3a1.7 1.7 0 0 0 1 1.6 1.7 1.7 0 0 0 1.9-.3l.1-.1L19.8 7l-.1.1a1.7 1.7 0 0 0-.3 1.9 1.7 1.7 0 0 0 1.6 1h.2v4H21a1.7 1.7 0 0 0-1.6 1Z"/>',
    'send': '<path d="m22 2-7 20-4-9-9-4Z M22 2 11 13"/>',
    'back': '<path d="m15 18-6-6 6-6"/>',
    'more': '<circle cx="5" cy="12" r="1"/><circle cx="12" cy="12" r="1"/><circle cx="19" cy="12" r="1"/>',
    'qr':
        '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><path d="M14 14h3v3h-3zM20 14v.01M14 20h.01M17 17h4v4h-4"/>',
    'scan':
        '<path d="M4 8V6a2 2 0 0 1 2-2h2M16 4h2a2 2 0 0 1 2 2v2M20 16v2a2 2 0 0 1-2 2h-2M8 20H6a2 2 0 0 1-2-2v-2M7 12h10"/>',
    'share': '<circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/><path d="m8.6 13.5 6.8 4M15.4 6.5l-6.8 4"/>',
    'copy': '<rect x="9" y="9" width="12" height="12" rx="2"/><path d="M5 15H4a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h10a1 1 0 0 1 1 1v1"/>',
    'note': '<path d="M14 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V9Z"/><path d="M14 3v6h6M8 13h8M8 17h5"/>',
    'logout': '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>',
    'help': '<circle cx="12" cy="12" r="9"/><path d="M9.5 9.2a2.6 2.6 0 0 1 5 .9c0 1.7-2.5 2.3-2.5 3.9M12 17.2v.1"/>',
    'trash': '<path d="M3 6h18M8 6V4h8v2M6 6l1 15h10l1-15"/>',
    'edit': '<path d="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z"/>',
    'image': '<rect x="3" y="3" width="18" height="18" rx="3"/><circle cx="9" cy="9" r="2"/><path d="m21 15-5-5L5 21"/>',
    'close': '<path d="M18 6 6 18M6 6l12 12"/>',
  };

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? TB.navy;
    final svg = '<svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.8" '
        'stroke-linecap="round" stroke-linejoin="round" xmlns="http://www.w3.org/2000/svg">${_paths[name] ?? ''}</svg>';
    return SvgPicture.string(
      svg,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
    );
  }
}

// ─────────────────────────────── Surfaces ───────────────────────────────

/// White card with the design's soft border and solid drop shadow.
class TbCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color color;
  final VoidCallback? onTap;
  final bool shadow;
  final Color? borderColor;

  const TbCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(15),
    this.radius = 16,
    this.color = Colors.white,
    this.onTap,
    this.shadow = true,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final content = Padding(padding: padding, child: child);
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: r,
        border: Border.all(color: borderColor ?? TB.cardBorder, width: 1.5),
        boxShadow: shadow ? const [BoxShadow(color: TB.cardShadow, offset: Offset(0, 5))] : null,
      ),
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap, borderRadius: r, child: content),
            ),
    );
  }
}

/// Rounded square icon tile (`.icon-box`).
enum TbTone { blue, green, purple, amber, violet, sky, coral, yellow }

class TbIconBox extends StatelessWidget {
  final String icon;
  final TbTone tone;
  final double size;
  const TbIconBox(this.icon, {super.key, this.tone = TbTone.blue, this.size = 38});

  static (Color, Color) colors(TbTone tone) => switch (tone) {
        TbTone.blue => (const Color(0xFFE4E0FF), const Color(0xFF6251DC)),
        TbTone.green => (const Color(0xFFD9F5E9), const Color(0xFF16845B)),
        TbTone.purple => (const Color(0xFFFFE0F2), const Color(0xFFBD4788)),
        TbTone.amber => (const Color(0xFFFFF3E5), const Color(0xFFB86A12)),
        TbTone.violet => (const Color(0xFFF1EDFF), const Color(0xFF7655D5)),
        TbTone.sky => (const Color(0xFFDFF2FF), const Color(0xFF3182B8)),
        TbTone.coral => (const Color(0xFFFFE8E2), const Color(0xFFD95B48)),
        TbTone.yellow => (const Color(0xFFFFDB70), const Color(0xFF5A4311)),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = colors(tone);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * 0.29)),
      child: TbIcon(icon, size: size * 0.55, color: fg),
    );
  }
}

/// Small rounded label (`.pill`).
class TbPill extends StatelessWidget {
  final String text;
  final Color background;
  final Color foreground;
  final bool upper;
  const TbPill(
    this.text, {
    super.key,
    this.background = const Color(0xFFEDF2FF),
    this.foreground = TB.blue,
    this.upper = true,
  });

  const TbPill.blue(this.text, {super.key, this.upper = true})
      : background = const Color(0xFFEAE6FF),
        foreground = TB.blue;
  const TbPill.amber(this.text, {super.key, this.upper = true})
      : background = const Color(0xFFFFF3E5),
        foreground = const Color(0xFF9C5A0D);
  const TbPill.green(this.text, {super.key, this.upper = true})
      : background = const Color(0xFFDDF5EC),
        foreground = TB.green;
  const TbPill.neutral(this.text, {super.key, this.upper = true})
      : background = const Color(0xFFEEF0F4),
        foreground = const Color(0xFF697286);
  const TbPill.sun(this.text, {super.key, this.upper = true})
      : background = TB.sun,
        foreground = const Color(0xFF493B18);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(100)),
      child: Text(
        upper ? text.toUpperCase() : text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TB.label(10.5, color: foreground, spacing: upper ? 1 : 0.2),
      ),
    );
  }
}

// ─────────────────────────────── Headers ───────────────────────────────

/// Top-of-page header: small coral eyebrow, big title, optional action.
class TbPageHeader extends StatelessWidget {
  final String title;
  final String? eyebrow;
  final Widget? action;
  const TbPageHeader({super.key, required this.title, this.eyebrow, this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 10, 0, 22),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[
                  Text(
                    eyebrow!.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TB.label(11.5, color: TB.eyebrow, spacing: 1.4),
                  ),
                  const SizedBox(height: 5),
                ],
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TB.h(26)),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ],
      ),
    );
  }
}

/// Section title row (`.section-title`): eyebrow + title, optional link.
class TbSectionTitle extends StatelessWidget {
  final String title;
  final String? eyebrow;
  final bool sparkle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? actionIcon;
  final Color? eyebrowColor;

  const TbSectionTitle({
    super.key,
    required this.title,
    this.eyebrow,
    this.sparkle = false,
    this.actionLabel,
    this.onAction,
    this.actionIcon,
    this.eyebrowColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[
                  Text(
                    eyebrow!.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TB.label(11.5, color: eyebrowColor ?? TB.eyebrow, spacing: 1.4),
                  ),
                  const SizedBox(height: 5),
                ],
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: title),
                    if (sparkle) const TextSpan(text: '  ✦', style: TextStyle(color: TB.sun)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TB.h(19),
                ),
              ],
            ),
          ),
          if (actionLabel != null)
            TbTextButton(label: actionLabel!, onTap: onAction, icon: actionIcon),
        ],
      ),
    );
  }
}

/// Purple text link, e.g. "View trip".
class TbTextButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Widget? icon;
  const TbTextButton({super.key, required this.label, this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: const Color(0xFFD8CCE3), width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0xFFD8CCE3), offset: Offset(0, 2))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[icon!, const SizedBox(width: 4)],
                Text(label, style: TB.t(12.5, color: TB.blue, weight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Header for pages inside a trip (`.sub-header`): back, title, subtitle, action.
class TbSubHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String subtitle;
  final Widget? action;
  final VoidCallback? onBack;
  const TbSubHeader({super.key, required this.title, required this.subtitle, this.action, this.onBack});

  @override
  Size get preferredSize => const Size.fromHeight(70);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 70,
          padding: const EdgeInsets.fromLTRB(10, 6, 16, 8),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: TB.border))),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back',
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                icon: const TbIcon('back', size: 22),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TB.h(19)),
                    const SizedBox(height: 2),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TB.t(12, color: TB.muted)),
                  ],
                ),
              ),
              if (action != null) action!,
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────── Buttons ───────────────────────────────

/// Purple square "+" button (`.primary-icon`).
class TbPrimaryIconButton extends StatelessWidget {
  final String icon;
  final VoidCallback onTap;
  final String tooltip;
  const TbPrimaryIconButton({super.key, this.icon = 'plus', required this.onTap, required this.tooltip});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(color: TB.blueDark, offset: Offset(0, 3))],
        ),
        child: Material(
        color: TB.blue,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(width: 42, height: 42, child: Center(child: TbIcon(icon, size: 22, color: Colors.white))),
        ),
      ),
      ),
    );
  }
}

/// Round 40px button (`.round-button`).
class TbRoundButton extends StatelessWidget {
  final String icon;
  final VoidCallback? onTap;
  final String tooltip;
  final Color background;
  final Color foreground;
  final bool bordered;

  const TbRoundButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.background = Colors.white,
    this.foreground = TB.navy,
    this.bordered = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        shape: CircleBorder(side: bordered ? const BorderSide(color: TB.border) : BorderSide.none),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(width: 40, height: 40, child: Center(child: TbIcon(icon, size: 20, color: foreground))),
        ),
      ),
    );
  }
}

/// Full-width purple button (`.primary-button`).
class TbPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final String? icon;
  final Color color;
  const TbPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
    this.color = TB.blue,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          boxShadow: [
            BoxShadow(color: color == TB.blue ? TB.blueDark : Color.lerp(color, Colors.black, 0.35)!, offset: const Offset(0, 3)),
          ],
        ),
        child: Material(
        color: color,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(13),
          child: SizedBox(
            height: 50,
            width: double.infinity,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[TbIcon(icon!, size: 18, color: Colors.white), const SizedBox(width: 8)],
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TB.t(14, color: Colors.white, weight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// White outlined button used for secondary actions.
class TbOutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final Color foreground;
  const TbOutlineButton({super.key, required this.label, this.onPressed, this.icon, this.foreground = TB.navy});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: const BorderSide(color: TB.border, width: 1.5),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(13),
        child: SizedBox(
          height: 48,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[TbIcon(icon!, size: 18, color: foreground), const SizedBox(width: 8)],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TB.t(14, color: foreground, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────── Filters ───────────────────────────────

/// Horizontal pill tabs (`.filter-tabs`) with a hairline underneath.
class TbFilterTabs<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onChanged;
  const TbFilterTabs({super.key, required this.options, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(bottom: 12),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: TB.border))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (value, label) in options) ...[
              _FilterPill(label: label, active: value == selected, onTap: () => onChanged(value)),
              const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _FilterPill({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? const Color(0xFFFF8068) : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: active ? const Color(0xFFFF8068) : const Color(0xFFD9CFE3), width: 1.5)),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            label,
            style: TB.t(12, color: active ? Colors.white : TB.muted, weight: active ? FontWeight.w700 : FontWeight.w500),
          ),
        ),
      ),
    );
  }
}

/// Two-way segmented switch (`.scope-switch`).
class TbScopeSwitch<T> extends StatelessWidget {
  final List<(T, String, String)> options; // value, label, icon
  final T selected;
  final ValueChanged<T> onChanged;
  const TbScopeSwitch({super.key, required this.options, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFE7DEF3), borderRadius: BorderRadius.circular(13)),
      child: Row(
        children: [
          for (final (value, label, icon) in options)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(value),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 40,
                  decoration: BoxDecoration(
                    color: value == selected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: value == selected ? const [BoxShadow(color: Color(0xFFCFC3DF), offset: Offset(0, 3))] : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TbIcon(icon, size: 17, color: value == selected ? const Color(0xFF4E40BF) : TB.muted),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TB.t(12.5, color: value == selected ? const Color(0xFF4E40BF) : TB.muted, weight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small grey uppercase group label (`.date-label`).
class TbDateLabel extends StatelessWidget {
  final String text;
  final Color color;
  const TbDateLabel(this.text, {super.key, this.color = TB.faint});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(text.toUpperCase(), style: TB.label(11, color: color, spacing: 1.3)),
    );
  }
}

/// Progress bar (`.progress`).
class TbProgress extends StatelessWidget {
  final double value;
  final Color color;
  final Color background;
  final double height;
  const TbProgress({
    super.key,
    required this.value,
    this.color = TB.blue,
    this.background = const Color(0xFFE8EBF2),
    this.height = 5,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: background)),
            FractionallySizedBox(
              widthFactor: value.clamp(0.0, 1.0),
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(9)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cream page background with the design's faint yellow dot grid.
class TbDotted extends StatelessWidget {
  final Widget child;
  const TbDotted({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: TB.bg,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _Dots()))),
          child,
        ],
      ),
    );
  }
}

class _Dots extends CustomPainter {
  const _Dots();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x55F2C94C);
    const gap = 18.0;
    for (var y = gap / 2; y < size.height; y += gap) {
      for (var x = gap / 2; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Dots oldDelegate) => false;
}
