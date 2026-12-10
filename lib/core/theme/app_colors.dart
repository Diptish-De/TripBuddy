import 'package:flutter/material.dart';

/// Brand + semantic colors that look the same in light and dark mode.
/// Surface/text colors that depend on brightness live in [AppPalette].
class AppColors {
  AppColors._();

  // ── Brand ──
  static const Color primaryPurple = Color(0xFF6C63FF);
  static const Color primaryCyan = Color(0xFF00C2E8);
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primaryPurple, primaryCyan],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ── Accent ──
  static const Color accent = Color(0xFFFF6B6B);
  static const Color accentOrange = Color(0xFFFF9F43);

  // ── Semantic ──
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF3B82F6);

  // ── Dark surfaces ──
  static const Color darkBackground = Color(0xFF0A0E1A);
  static const Color darkSurface = Color(0xFF12182B);
  static const Color darkSurfaceAlt = Color(0xFF1A2138);
  static const Color darkSurfaceHigh = Color(0xFF242D4A);

  // ── Light surfaces ──
  static const Color lightBackground = Color(0xFFF4F6FB);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFF0F2F8);
  static const Color lightSurfaceHigh = Color(0xFFE4E8F1);

  // ── Category Colors ──
  static const Color categoryFood = Color(0xFFFF6B6B);
  static const Color categoryTransport = Color(0xFF3B82F6);
  static const Color categoryStay = Color(0xFFF59E0B);
  static const Color categoryActivity = Color(0xFF22C55E);
  static const Color categoryShopping = Color(0xFFEC4899);
  static const Color categorySettlement = Color(0xFF14B8A6);
  static const Color categoryOther = Color(0xFF8B95A7);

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

  /// Deterministic, pleasant color for a person, based on their id/name.
  static const List<Color> _avatarColors = [
    Color(0xFF6C63FF),
    Color(0xFF0EA5E9),
    Color(0xFF14B8A6),
    Color(0xFF22C55E),
    Color(0xFFF59E0B),
    Color(0xFFF97316),
    Color(0xFFEF4444),
    Color(0xFFEC4899),
    Color(0xFFA855F7),
  ];

  static Color avatarColor(String seed) {
    if (seed.isEmpty) return _avatarColors.first;
    var hash = 0;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return _avatarColors[hash % _avatarColors.length];
  }

  /// Deterministic cover gradient for a trip.
  static const List<List<Color>> _tripGradients = [
    [Color(0xFF6C63FF), Color(0xFF00C2E8)],
    [Color(0xFFFF6B6B), Color(0xFFFF9F43)],
    [Color(0xFF11998E), Color(0xFF38EF7D)],
    [Color(0xFF8E2DE2), Color(0xFFFF6CAB)],
    [Color(0xFF0F2027), Color(0xFF2C7DA0)],
    [Color(0xFFF7971E), Color(0xFFFFD200)],
    [Color(0xFF4568DC), Color(0xFFB06AB3)],
    [Color(0xFF00B4DB), Color(0xFF0083B0)],
  ];

  static LinearGradient tripGradient(String seed) {
    var hash = 0;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    final colors = _tripGradients[hash % _tripGradients.length];
    return LinearGradient(
      colors: colors,
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }
}
