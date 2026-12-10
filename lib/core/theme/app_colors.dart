import 'package:flutter/material.dart';

/// Brand + semantic colors that look the same in light and dark mode.
/// Surface/text colors that depend on brightness live in [AppPalette].
///
/// Palette follows the "playful travel" Figma design: cream paper, a purple
/// brand, coral/sun/mint accents and dark ink outlines.
class AppColors {
  AppColors._();

  // ── Brand ──
  static const Color primaryPurple = Color(0xFF6657E8);
  static const Color primaryPurpleDark = Color(0xFF4739AE); // chunky button "shadow"
  static const Color primaryLilac = Color(0xFF9B6DEA);
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primaryPurple, primaryLilac],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ── Playful accents ──
  static const Color coral = Color(0xFFFF8068);
  static const Color coralDark = Color(0xFFD95B48);
  static const Color eyebrow = Color(0xFFEF775F); // small uppercase labels
  static const Color sun = Color(0xFFFFD166);
  static const Color butter = Color(0xFFFFF4A8);
  static const Color mint = Color(0xFF49C9A5);
  static const Color sky = Color(0xFFBDEBFF);
  static const Color ink = Color(0xFF353149); // outlines on sticker cards
  static const Color navy = Color(0xFF282741);

  // ── Pastel tiles (light mode; use `palette.tile()` to adapt to dark) ──
  static const Color tileLavender = Color(0xFFEFEAFF);
  static const Color tileMint = Color(0xFFDFF7F0);
  static const Color tilePeach = Color(0xFFFFE8E2);
  static const Color tileSky = Color(0xFFE8F3FF);
  static const Color tileButter = Color(0xFFFFF0C7);
  static const Color tilePink = Color(0xFFF6E4FF);
  static const Color tileBlue = Color(0xFFE3F6FF);

  // ── Accent (kept for older call sites) ──
  static const Color accent = coral;
  static const Color accentOrange = Color(0xFFFFA94D);

  // ── Semantic ──
  static const Color success = Color(0xFF259B78);
  static const Color warning = Color(0xFFE39635);
  static const Color error = Color(0xFFE5484D);
  static const Color info = Color(0xFF3182B8);

  // ── Dark surfaces ──
  static const Color darkBackground = Color(0xFF15142A);
  static const Color darkSurface = Color(0xFF201E38);
  static const Color darkSurfaceAlt = Color(0xFF29274A);
  static const Color darkSurfaceHigh = Color(0xFF353358);

  // ── Light surfaces ──
  static const Color lightBackground = Color(0xFFFFF9F2);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFF8F3FC);
  static const Color lightSurfaceHigh = Color(0xFFEEE7F6);

  // ── Category Colors ──
  static const Color categoryFood = Color(0xFFF26B52);
  static const Color categoryTransport = Color(0xFF4F7FE8);
  static const Color categoryStay = Color(0xFFE39635);
  static const Color categoryActivity = Color(0xFF259B78);
  static const Color categoryShopping = Color(0xFFD9559A);
  static const Color categorySettlement = Color(0xFF14A39A);
  static const Color categoryOther = Color(0xFF8C88A0);

  static Color getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'food':
        return categoryFood;
      case 'transport':
        return categoryTransport;
      case 'stay':
        return categoryStay;
      case 'activity':
        return categoryActivity;
      case 'shopping':
        return categoryShopping;
      case 'settlement':
        return categorySettlement;
      default:
        return categoryOther;
    }
  }

  static IconData getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'food':
        return Icons.restaurant_rounded;
      case 'transport':
        return Icons.directions_car_rounded;
      case 'stay':
        return Icons.hotel_rounded;
      case 'activity':
        return Icons.hiking_rounded;
      case 'shopping':
        return Icons.shopping_bag_rounded;
      case 'settlement':
        return Icons.handshake_rounded;
      default:
        return Icons.category_rounded;
    }
  }

  static int _hash(String seed) {
    var hash = 0;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash;
  }

  /// Pastel avatar tones from the design: (background, initials).
  static const List<(Color, Color)> _avatarTones = [
    (Color(0xFFF6C8A8), Color(0xFF753D23)), // peach
    (Color(0xFFB9E3D1), Color(0xFF185B46)), // mint
    (Color(0xFFD8CDF7), Color(0xFF514080)), // purple
    (Color(0xFFF7D991), Color(0xFF6B4B05)), // gold
    (Color(0xFFC9DCFF), Color(0xFF31508E)), // blue
    (Color(0xFFF9CFE3), Color(0xFF8A2F5C)), // pink
  ];

  /// Deterministic pastel tone for a person, based on their id/name.
  static (Color, Color) avatarTone(String seed) =>
      seed.isEmpty ? _avatarTones.first : _avatarTones[_hash(seed) % _avatarTones.length];

  /// Readable accent color for a person (e.g. their name in chat).
  static Color avatarColor(String seed) => avatarTone(seed).$2;

  /// Deterministic pastel tile for a trip (cards, icons).
  static const List<Color> _tripTiles = [
    tileSky,
    tileMint,
    tileLavender,
    tileButter,
    tilePeach,
    tilePink,
  ];

  static Color tripTile(String seed) => _tripTiles[_hash(seed) % _tripTiles.length];

  /// Deterministic playful gradient for a trip.
  static const List<List<Color>> _tripGradients = [
    [Color(0xFF4FA9DC), Color(0xFF6657E8)],
    [Color(0xFFFF8068), Color(0xFFFFB547)],
    [Color(0xFF49C9A5), Color(0xFF4FA9DC)],
    [Color(0xFF6657E8), Color(0xFF9B6DEA)],
    [Color(0xFFFF9ABF), Color(0xFF9B6DEA)],
    [Color(0xFFFFB547), Color(0xFFFF8068)],
  ];

  static LinearGradient tripGradient(String seed) {
    final colors = _tripGradients[_hash(seed) % _tripGradients.length];
    return LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight);
  }
}
