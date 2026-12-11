import 'package:flutter/material.dart';

/// One cohesive visual identity for the whole app — ROYAL CASINO.
///
/// Deep green felt, dark casino black-green, warm gold as the single
/// primary accent, cream-white cards. No generic purple gradients, no
/// default Flutter blue, no bright cyan: the old teal secondary is now
/// a muted felt green ("emerald"). All screens use these tokens instead
/// of hardcoding colours, so the whole game reads as one casino room:
/// home / login, lobby, game table, score pill, victory card.
class ArenaColors {
  // Casino room
  static const ink = Color(0xFF090E17);
  static const surface = Color(0xFF141D2B);
  static const panel = Color(0xFF172333);
  static const panelLight = Color(0xFF202F40);
  // Green felt
  static const felt = Color(0xFF183F46);
  static const feltDark = Color(0xFF102831);
  static const feltLight = Color(0xFF23555A);
  static const feltBright = Color(0xFF286B64);
  // Wooden table rim
  static const wood = Color(0xFF665344);
  static const woodDark = Color(0xFF3E3431);
  static const woodDeep = Color(0xFF24232B);
  // Gold — the one primary accent
  static const gold = Color(0xFFEBC78B);
  static const goldDeep = Color(0xFFB38D59);
  static const goldSoft = Color(0xFFF4D9A7);
  static const champagne = Color(0xFFE6C99B);
  // Muted felt-green secondary (was bright cyan 0xFF48E5C2).
  // Kept under the old name so every screen that used it re-skins
  // automatically; new code should use `emerald`.
  static const cyan = Color(0xFF70C5B2);
  static const emerald = Color(0xFF70C5B2);
  static const cream = Color(0xFFF2EDE3);
  static const cardWhite = Color(0xFFFFF9ED);
  static const danger = Color(0xFFFF6B6B);
  static const ruby = Color(0xFFD96A6A);
}

ThemeData buildArenaTheme() {
  const ink = ArenaColors.ink;
  const surface = ArenaColors.surface;
  const gold = ArenaColors.gold;
  const emerald = ArenaColors.emerald;

  final base = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: ink,
    colorScheme: ColorScheme.fromSeed(
      seedColor: gold,
      brightness: Brightness.dark,
      primary: gold,
      secondary: emerald,
      surface: surface,
      error: const Color(0xFFFF6B6B),
    ),
    fontFamily: 'ArenaSans',
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: ArenaColors.cream, displayColor: ArenaColors.cream),
    visualDensity: VisualDensity.standard,
    tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 350)),

    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'ArenaSans',
        fontWeight: FontWeight.w800,
        fontSize: 18,
        color: Colors.white,
      ),
    ),

    // Primary action = warm gold on ink. Secondary = gold-outlined on
    // dark felt, never a second saturated colour competing with gold.
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(56, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: gold,
        foregroundColor: ink,
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        elevation: 2,
        shadowColor: gold.withOpacity(0.35),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(56, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        foregroundColor: ArenaColors.cream,
        side: BorderSide(color: gold.withOpacity(0.45)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: gold,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),

    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: gold.withOpacity(0.18)),
      ),
    ),

    listTileTheme: const ListTileThemeData(
      iconColor: Colors.white54,
      textColor: Colors.white,
    ),

    dividerTheme: const DividerThemeData(
      color: Colors.white10,
      thickness: 1,
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      hintStyle: const TextStyle(color: Colors.white24),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: gold, width: 1.5),
      ),
    ),

    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xFF202F40),
      contentTextStyle: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
  );
}
