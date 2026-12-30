import 'package:flutter/material.dart';

const kTeal = Color(0xFF0E7C6B);
const kTealDeep = Color(0xFF0A5C50);
const kTealLight = Color(0xFF0F8A74);
const kAppBg = Color(0xFFF2F7F5);
const kDarkBg = Color(0xFF0D1412);
const kDarkCard = Color(0xFF17211E);
const kDarkLine = Color(0xFF26332F);
const kLightLine = Color(0xFFE4ECE8);
const kMutedLight = Color(0xFF6E7F79);
const kMutedDark = Color(0xFF93A49D);
const kGreen = Color(0xFF16A34A);
const kRed = Color(0xFFDC2626);
const kAmber = Color(0xFFD97706);

const LinearGradient kTealGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [kTealLight, kTealDeep],
);

ThemeData buildLightTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: kTeal,
      brightness: Brightness.light,
      primary: kTeal,
      surface: Colors.white,
    ),
    scaffoldBackgroundColor: kAppBg,
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: kAppBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    dividerColor: kLightLine,
  );
}

ThemeData buildDarkTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: kTeal,
      brightness: Brightness.dark,
      primary: kTealLight,
      surface: kDarkCard,
    ),
    scaffoldBackgroundColor: kDarkBg,
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: kDarkBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    dividerColor: kDarkLine,
  );
}

// ---- theme-aware palette helpers -------------------------------------------
bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

Color cardColor(BuildContext c) => isDark(c) ? kDarkCard : Colors.white;

Color lineColor(BuildContext c) => isDark(c) ? kDarkLine : kLightLine;

Color mutedColor(BuildContext c) => isDark(c) ? kMutedDark : kMutedLight;

Color inputColor(BuildContext c) => isDark(c) ? const Color(0xFF1C2925) : Colors.white;

Color textColor(BuildContext c) =>
    isDark(c) ? const Color(0xFFE9F1EE) : const Color(0xFF132420);

BoxShadow softShadow(BuildContext c) => BoxShadow(
      color: isDark(c) ? Colors.black.withValues(alpha: 0.45) : const Color(0x140A3C32),
      blurRadius: 20,
      offset: const Offset(0, 6),
    );
