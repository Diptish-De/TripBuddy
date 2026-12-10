import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Headings and amounts use chunky Nunito; body text uses Inter
/// (as in the Figma design).
class AppTypography {
  AppTypography._();

  // ── Headings (Nunito) ──
  static TextStyle get displayLarge => GoogleFonts.nunito(
    fontSize: 40,
    fontWeight: FontWeight.w900,
    letterSpacing: -1.2,
    height: 1.1,
  );

  static TextStyle get displayMedium => GoogleFonts.nunito(
    fontSize: 32,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.9,
    height: 1.15,
  );

  static TextStyle get displaySmall => GoogleFonts.nunito(
    fontSize: 28,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.6,
    height: 1.2,
  );

  static TextStyle get headlineLarge => GoogleFonts.nunito(
    fontSize: 25,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.7,
    height: 1.2,
  );

  static TextStyle get headlineMedium => GoogleFonts.nunito(
    fontSize: 20,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.3,
    height: 1.25,
  );

  static TextStyle get headlineSmall => GoogleFonts.nunito(
    fontSize: 18,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
    height: 1.3,
  );

  // ── Body (Inter) ──
  static TextStyle get bodyLarge => GoogleFonts.inter(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static TextStyle get bodyMedium => GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static TextStyle get bodySmall => GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );

  // ── Labels ──
  static TextStyle get labelLarge => GoogleFonts.inter(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
    height: 1.4,
  );

  static TextStyle get labelMedium => GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
    height: 1.4,
  );

  static TextStyle get labelSmall => GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.2,
    height: 1.3,
  );

  // ── Captions & Overline ──
  static TextStyle get caption => GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.3,
    height: 1.3,
  );

  /// Small uppercase "eyebrow" label (e.g. QUICK GLANCE).
  static TextStyle get overline => GoogleFonts.inter(
    fontSize: 10,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.3,
    height: 1.3,
  );

  // ── Number Display (for amounts) ──
  static TextStyle get amountLarge => GoogleFonts.nunito(
    fontSize: 30,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.5,
    height: 1.1,
  );

  static TextStyle get amountMedium => GoogleFonts.nunito(
    fontSize: 20,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.3,
    height: 1.2,
  );

  static TextStyle get amountSmall => GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );
}
