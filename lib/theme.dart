import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colors, matching the recruitment website (blue hero, white cards).
class XC {
  static const bg = Color(0xFFF4F6FB);
  static const card = Colors.white;
  static const ink = Color(0xFF0F172A);
  static const ink2 = Color(0xFF64748B);
  static const ink3 = Color(0xFF94A3B8);
  static const line = Color(0xFFE2E8F0);
  static const primary = Color(0xFF2563EB);
  static const primaryDark = Color(0xFF1D4ED8);
  static const primarySoft = Color(0xFFEFF4FF);
  static const red = Color(0xFFDC2626);
  static const redSoft = Color(0xFFFEF2F2);
  static const orange = Color(0xFFEA580C);
  static const orangeSoft = Color(0xFFFFF4EC);
  static const green = Color(0xFF16A34A);
  static const gold = Color(0xFFF5B83D);
  static const navy = Color(0xFF0B2545);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: XC.bg,
    colorScheme: ColorScheme.fromSeed(seedColor: XC.primary, primary: XC.primary, surface: XC.bg),
  );
  return base.copyWith(
    textTheme: GoogleFonts.poppinsTextTheme(base.textTheme).apply(bodyColor: XC.ink, displayColor: XC.ink),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      // Placeholders in a light grey, so typed text stands out.
      hintStyle: const TextStyle(color: XC.ink3, fontWeight: FontWeight.w400),
      labelStyle: const TextStyle(color: XC.ink3, fontWeight: FontWeight.w400),
      floatingLabelStyle: const TextStyle(color: XC.ink2),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: XC.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: XC.line),
      ),
      // Without this, disabled fields get Material's dark grey outline and stand out more than enabled ones.
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: XC.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: XC.primary, width: 2),
      ),
    ),
  );
}

const tTitle = TextStyle(fontSize: 24, fontWeight: FontWeight.w700);
const tH2 = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const tSub = TextStyle(fontSize: 14, color: XC.ink2, height: 1.4);
const tSmall = TextStyle(fontSize: 12, color: XC.ink2, height: 1.4);
