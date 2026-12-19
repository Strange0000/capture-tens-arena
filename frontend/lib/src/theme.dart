import 'package:flutter/material.dart';

/// High-Energy Esports Card Arena design system (Marvel Snap × Valorant).
///
/// Sharp chamfered geometry, diagonal split-screen compositions, obsidian
/// gunmetal slate, fiery amber-gold as the primary strike accent, electric
/// teal for Your Team, impact crimson for Opponents, bold condensed
/// Barlow Condensed display typography + crisp Space Grotesk UI.
class ArenaAssets {
  static const crestEmblem = 'assets/images/esports_poster_ranked.jpg';
  static const cardBack = 'assets/images/velvet_card_back.jpg';
  static const feltTexture = 'assets/images/velvet_felt_texture.jpg';
  static const victoryTrophy = 'assets/images/velvet_victory_trophy.jpg';
  static const loadingBackdrop = 'assets/images/esports_arena_bg.jpg';
  static const gameBackdrop = 'assets/images/esports_arena_bg.jpg';
  static const lobbyBackdrop = 'assets/images/esports_arena_bg.jpg';
  static const posterRanked = 'assets/images/esports_poster_ranked.jpg';
  static const posterBots = 'assets/images/esports_poster_bots.jpg';
  static const posterSalon = 'assets/images/esports_poster_salon.jpg';
  static const vipInviteSeal = 'assets/images/vip_invite_seal.png';
}

class ArenaColors {
  // Obsidian & tactical gunmetal slate
  static const ink = Color(0xFF07090F);
  static const inkSoft = Color(0xFF0C101A);
  static const surface = Color(0xFF101624);
  static const panel = Color(0xFF111827);
  static const panelLight = Color(0xFF172033);
  static const panelElevated = Color(0xFF1E2940);

  // Tactical midnight-teal arena table surface
  static const felt = Color(0xFF0E1D2F);
  static const feltDark = Color(0xFF08111D);
  static const feltLight = Color(0xFF162C46);
  static const feltBright = Color(0xFF1D3E5E);

  // Brushed carbon-titanium rim (replaces brown wood bolster)
  static const wood = Color(0xFF232C3F);
  static const woodLight = Color(0xFF394661);
  static const woodDark = Color(0xFF151B28);
  static const woodDeep = Color(0xFF0B0E17);

  // Primary strike accent: Fiery Amber → Solar Gold
  static const goldHighlight = Color(0xFFFFE57F);
  static const goldSoft = Color(0xFFFFB703);
  static const gold = Color(0xFFFF8C1A);
  static const goldDeep = Color(0xFFE65100);
  static const goldDark = Color(0xFF8C2D00);
  static const champagne = Color(0xFFFED7AA);

  // Team coding: Electric Teal (Your Team) vs Impact Crimson (Opponents)
  static const cyan = Color(0xFF00E5C4);
  static const emerald = Color(0xFF00E5C4);
  static const emeraldDeep = Color(0xFF008A76);
  static const ruby = Color(0xFFFF2E54);
  static const rubyDeep = Color(0xFF9E112D);
  static const danger = Color(0xFFFF3B5C);

  // Bone white & crisp slate inks
  static const cream = Color(0xFFF8FAFC);
  static const creamMuted = Color(0xFF94A3B8);
  static const cardWhite = Color(0xFFFFFCF7);
  static const cardShade = Color(0xFFE2E8F0);
  static const pipRed = Color(0xFFE11D48);
  static const pipBlack = Color(0xFF0F172A);

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [goldHighlight, goldSoft, gold, Color(0xFFFF5E1A)],
  );

  static const goldBevelGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [goldHighlight, gold, Color(0xFFFF5E1A), emerald],
  );

  static const tealGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF7CFCE6), emerald, Color(0xFF00A896)],
  );

  static const crimsonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF758F), ruby, Color(0xFFC9184A)],
  );
}

class ArenaFonts {
  static const display = 'BarlowCondensed';
  static const ui = 'SpaceGrotesk';
}

class ArenaText {
  static TextStyle display({
    double size = 30,
    FontWeight weight = FontWeight.w900,
    Color color = ArenaColors.cream,
    double letterSpacing = 0.8,
    double height = 1.0,
    FontStyle fontStyle = FontStyle.normal,
  }) =>
      TextStyle(
        fontFamily: ArenaFonts.display,
        fontFamilyFallback: const ['Impact', 'Arial Narrow', 'sans-serif'],
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
        fontStyle: fontStyle,
      );

  static TextStyle ui({
    double size = 14,
    FontWeight weight = FontWeight.w600,
    Color color = ArenaColors.cream,
    double letterSpacing = 0.0,
    double height = 1.3,
    bool tabular = false,
  }) =>
      TextStyle(
        fontFamily: ArenaFonts.ui,
        fontFamilyFallback: const ['Roboto', 'sans-serif'],
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
        fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
      );
}

ThemeData buildArenaTheme() {
  const ink = ArenaColors.ink;
  const surface = ArenaColors.surface;
  const gold = ArenaColors.gold;
  const emerald = ArenaColors.emerald;

  final base = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: ink,
    fontFamily: ArenaFonts.ui,
    colorScheme: ColorScheme.fromSeed(
      seedColor: gold,
      brightness: Brightness.dark,
      primary: gold,
      secondary: emerald,
      surface: surface,
      error: ArenaColors.danger,
    ),
  );

  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      iconTheme: const IconThemeData(color: ArenaColors.cream),
      titleTextStyle: ArenaText.display(
        size: 22,
        weight: FontWeight.w900,
        color: ArenaColors.cream,
        letterSpacing: 1.2,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(56, 52),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        backgroundColor: gold,
        foregroundColor: ink,
        textStyle: ArenaText.display(
          size: 19,
          weight: FontWeight.w900,
          letterSpacing: 1.0,
        ),
        elevation: 4,
        shadowColor: gold.withValues(alpha: 0.45),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(56, 50),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        foregroundColor: ArenaColors.cream,
        side: BorderSide(color: ArenaColors.emerald.withValues(alpha: 0.5), width: 1.2),
        textStyle: ArenaText.ui(size: 14, weight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ArenaColors.goldSoft,
        textStyle: ArenaText.ui(weight: FontWeight.w700),
      ),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: ArenaColors.cream.withValues(alpha: 0.14)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ArenaColors.panel,
      shape: BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: ArenaColors.gold.withValues(alpha: 0.55), width: 1.4),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: ArenaColors.creamMuted,
      textColor: ArenaColors.cream,
    ),
    dividerTheme: DividerThemeData(
      color: ArenaColors.cream.withValues(alpha: 0.10),
      thickness: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ArenaColors.panelLight,
      hintStyle: TextStyle(color: ArenaColors.creamMuted.withValues(alpha: 0.55)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: ArenaColors.cream.withValues(alpha: 0.16)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: ArenaColors.cream.withValues(alpha: 0.16)),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
        borderSide: BorderSide(color: ArenaColors.emerald, width: 1.8),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ArenaColors.panelElevated,
      elevation: 12,
      contentTextStyle: ArenaText.ui(
        size: 13.5,
        color: ArenaColors.cream,
        weight: FontWeight.w700,
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      behavior: SnackBarBehavior.floating,
      shape: BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: ArenaColors.gold.withValues(alpha: 0.72), width: 1.4),
      ),
    ),
  );
}
