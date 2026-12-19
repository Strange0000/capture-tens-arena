import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/rank_info.dart';
import '../services/avatar_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/ambient_motion.dart';
import '../widgets/arena_avatar.dart';
import '../widgets/royal_widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    if (!app.isLoggedIn) {
      if (app.isAuthChecking) {
        return const Scaffold(
          backgroundColor: ArenaColors.ink,
          body: Center(child: CircularProgressIndicator(color: ArenaColors.gold)),
        );
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/', (r) => false);
        }
      });
      return const Scaffold(
        backgroundColor: ArenaColors.ink,
        body: Center(child: CircularProgressIndicator(color: ArenaColors.gold)),
      );
    }

    final match = app.match;
    final captures = match?.captures;
    final rank = app.rankInfo ?? RankInfo.fromMmr(0);
    final stats = app.statistics ?? {};
    final tierColor = rank.color;
    final name = app.username ?? 'Guest Player';
    final progress = rank.progressInTier.clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: ArenaColors.ink,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: ArenaColors.cream),
        title: Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Text(
            'OPERATOR DOSSIER',
            style: ArenaText.display(
              size: 24,
              weight: FontWeight.w900,
              color: ArenaColors.goldHighlight,
              letterSpacing: 1.4,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ),
      body: RoyalBackground(
        showDiagonalSplit: true,
        motionIntensity: 0.78,
        child: Stack(
          children: [
            const Positioned.fill(
              child: KineticWatermarkTen(
                text: 'PRO',
                alignment: Alignment(1.06, -0.45),
                fontSize: 320,
                angle: -0.12,
                color: ArenaColors.gold,
                opacity: 0.045,
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 36),
                    children: [
                      // Hero Identity Dossier Banner
                      Container(
                        decoration: ShapeDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color.lerp(ArenaColors.panelElevated, tierColor, 0.22)!,
                              ArenaColors.panel.withValues(alpha: 0.96),
                              Color.lerp(ArenaColors.inkSoft, ArenaColors.emerald, 0.10)!,
                            ],
                          ),
                          shape: BeveledRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: tierColor.withValues(alpha: 0.72), width: 1.6),
                          ),
                          shadows: [
                            BoxShadow(
                              color: tierColor.withValues(alpha: 0.22),
                              blurRadius: 28,
                            ),
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.78),
                              blurRadius: 26,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              top: 0,
                              left: 16,
                              right: 16,
                              child: Container(
                                height: 2.5,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.transparent,
                                      tierColor,
                                      ArenaColors.gold,
                                      ArenaColors.emerald,
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  // Live selected esports avatar crest
                                  ValueListenableBuilder<String>(
                                    valueListenable: AvatarService.instance.selectedId,
                                    builder: (_, selectedId, __) {
                                      final preset = AvatarCatalog.byId(selectedId);
                                      return Container(
                                        width: 96,
                                        height: 96,
                                        decoration: ShapeDecoration(
                                          color: ArenaColors.ink,
                                          shape: BeveledRectangleBorder(
                                            borderRadius: BorderRadius.circular(16),
                                            side: BorderSide(
                                              color: preset.accent,
                                              width: 2.2,
                                            ),
                                          ),
                                          shadows: [
                                            BoxShadow(
                                              color: preset.accent.withValues(alpha: 0.48),
                                              blurRadius: 28,
                                              spreadRadius: 2,
                                            ),
                                          ],
                                        ),
                                        alignment: Alignment.center,
                                        child: ArenaAvatarArt(
                                          preset: preset,
                                          size: 90,
                                          circular: false,
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 14),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                    child: Text(
                                      name.toUpperCase(),
                                      textAlign: TextAlign.center,
                                      style: ArenaText.display(
                                        size: 34,
                                        weight: FontWeight.w900,
                                        color: ArenaColors.cream,
                                        letterSpacing: 1.2,
                                        fontStyle: FontStyle.italic,
                                        height: 0.96,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Transform(
                                    transform: Matrix4.skewX(-0.18),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: tierColor.withValues(alpha: 0.16),
                                        border: Border.all(color: tierColor, width: 1.2),
                                      ),
                                      child: Transform(
                                        transform: Matrix4.skewX(0.18),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Image.asset(
                                              rank.icon,
                                              height: 20,
                                              width: 20,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) => Icon(
                                                Icons.military_tech_rounded,
                                                color: tierColor,
                                                size: 18,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '${rank.displayName.toUpperCase()}  ·  ${rank.mmr} MMR',
                                              style: ArenaText.ui(
                                                color: tierColor,
                                                size: 12.5,
                                                weight: FontWeight.w800,
                                                tabular: true,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'SEASON ${rank.seasonDisplay}  ·  PEAK ${rank.peakMmr} MMR',
                                    textAlign: TextAlign.center,
                                    style: ArenaText.ui(
                                      color: ArenaColors.creamMuted,
                                      size: 11,
                                      weight: FontWeight.w700,
                                      letterSpacing: 1.0,
                                      tabular: true,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        rank.displayName.toUpperCase(),
                                        style: ArenaText.ui(
                                          color: tierColor,
                                          weight: FontWeight.w800,
                                          size: 11,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                      Text(
                                        'NEXT TIER: ${rank.nextTierMmr} MMR',
                                        style: ArenaText.ui(
                                          color: ArenaColors.goldSoft,
                                          size: 11,
                                          weight: FontWeight.w700,
                                          tabular: true,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 7),
                                  Transform(
                                    transform: Matrix4.skewX(-0.22),
                                    child: Container(
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: ArenaColors.ink.withValues(alpha: 0.78),
                                        border: Border.all(
                                          color: ArenaColors.cream.withValues(alpha: 0.14),
                                        ),
                                      ),
                                      alignment: Alignment.centerLeft,
                                      child: FractionallySizedBox(
                                        widthFactor: progress.clamp(0.03, 1.0),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [tierColor, ArenaColors.gold, ArenaColors.emerald],
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: tierColor.withValues(alpha: 0.55),
                                                blurRadius: 10,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 22),
                      const _EsportsSectionTag('CHOOSE AVATAR · SHOWN IN GAME', ArenaColors.gold),
                      const _AvatarPickerGrid(),

                      const SizedBox(height: 22),
                      const _EsportsSectionTag('SEASON STATS', ArenaColors.gold),
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              label: 'WINS',
                              value: '${rank.wins}',
                              icon: Icons.emoji_events_rounded,
                              color: ArenaColors.emerald,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              label: 'LOSSES',
                              value: '${rank.losses}',
                              icon: Icons.close_rounded,
                              color: ArenaColors.ruby,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatCard(
                              label: 'WIN RATE',
                              value: rank.winRate,
                              icon: Icons.trending_up_rounded,
                              color: ArenaColors.goldSoft,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 22),
                      const _EsportsSectionTag('CAREER RECORDS', ArenaColors.emerald),
                      RoyalPanel(
                        borderRadius: 12,
                        accentColor: ArenaColors.emerald,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            _StatRow(Icons.sports_esports_rounded, 'Total Matches', '${stats['matches'] ?? 0}', ArenaColors.cream),
                            const Divider(height: 22),
                            _StatRow(Icons.star_rounded, 'Tens Captured', '${stats['tensCaptured'] ?? 0}', ArenaColors.goldSoft),
                            const Divider(height: 22),
                            _StatRow(Icons.bolt_rounded, 'Aces Captured', '${stats['acesCaptured'] ?? 0}', ArenaColors.cream),
                            const Divider(height: 22),
                            _StatRow(Icons.local_fire_department_rounded, 'Current Win Streak', '${stats['currentWinStreak'] ?? 0}', ArenaColors.emerald),
                            const Divider(height: 22),
                            _StatRow(Icons.military_tech_rounded, 'Best Win Streak', '${stats['bestWinStreak'] ?? 0}', ArenaColors.gold),
                          ],
                        ),
                      ),

                      if (captures != null) ...[
                        const SizedBox(height: 22),
                        const _EsportsSectionTag('LIVE MATCH', ArenaColors.ruby),
                        RoyalPanel(
                          borderRadius: 12,
                          accentColor: ArenaColors.ruby,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              _StatRow(Icons.shield_rounded, 'Tens (Team A)', '${captures.a.tens}', ArenaColors.emerald),
                              const Divider(height: 18),
                              _StatRow(Icons.shield_outlined, 'Tens (Team B)', '${captures.b.tens}', ArenaColors.ruby),
                              const Divider(height: 18),
                              _StatRow(Icons.style_rounded, 'Cards (A / B)', '${captures.a.cards} / ${captures.b.cards}', ArenaColors.cream),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 26),
                      RoyalGoldButton(
                        label: 'Sign Out',
                        icon: Icons.logout_rounded,
                        primary: false,
                        height: 50,
                        onTap: () async {
                          await app.logout();
                          if (context.mounted) {
                            Navigator.pushNamedAndRemoveUntil(
                              context,
                              '/',
                              (r) => false,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EsportsSectionTag extends StatelessWidget {
  const _EsportsSectionTag(this.title, this.accent);
  final String title;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 2),
      child: Row(
        children: [
          Transform(
            transform: Matrix4.skewX(-0.28),
            child: Container(width: 5, height: 16, color: accent),
          ),
          const SizedBox(width: 9),
          Text(
            title,
            style: ArenaText.display(
              size: 18,
              weight: FontWeight.w900,
              color: ArenaColors.cream,
              letterSpacing: 1.2,
              fontStyle: FontStyle.italic,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.16),
            ArenaColors.panel.withValues(alpha: 0.94),
          ],
        ),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: color.withValues(alpha: 0.55), width: 1.2),
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            style: ArenaText.display(
              color: ArenaColors.cream,
              size: 28,
              weight: FontWeight.w900,
              fontStyle: FontStyle.italic,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: ArenaText.ui(
              color: color,
              size: 10,
              weight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow(this.icon, this.label, this.value, this.accentColor);
  final IconData icon;
  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: accentColor.withValues(alpha: 0.88)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: ArenaText.ui(
              color: ArenaColors.creamMuted,
              size: 13.5,
              weight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          value,
          style: ArenaText.display(
            weight: FontWeight.w900,
            size: 22,
            color: accentColor,
            fontStyle: FontStyle.italic,
            height: 1.0,
          ),
        ),
      ],
    );
  }
}

class _AvatarPickerGrid extends StatelessWidget {
  const _AvatarPickerGrid();

  @override
  Widget build(BuildContext context) {
    final sw = MediaQuery.sizeOf(context).width;
    final cols = sw >= 620 ? 4 : 2;
    return ValueListenableBuilder<String>(
      valueListenable: AvatarService.instance.selectedId,
      builder: (context, selectedId, _) {
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: cols == 4 ? 0.92 : 1.15,
          ),
          itemCount: AvatarCatalog.presets.length,
          itemBuilder: (context, i) {
            final preset = AvatarCatalog.presets[i];
            final active = preset.id == selectedId;
            return GestureDetector(
              onTap: () {
                AvatarService.instance.select(preset.id);
                final sw = MediaQuery.sizeOf(context).width;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      width: sw > 420 ? 320 : null,
                      backgroundColor: ArenaColors.panel,
                      behavior: SnackBarBehavior.floating,
                      elevation: 14,
                      duration: const Duration(milliseconds: 1600),
                      shape: BeveledRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(color: preset.accent, width: 1.5),
                      ),
                      content: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: ShapeDecoration(
                              color: ArenaColors.ink,
                              shape: BeveledRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                                side: BorderSide(color: preset.accent, width: 1.2),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: ArenaAvatarArt(
                              preset: preset,
                              size: 32,
                              circular: false,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'AVATAR EQUIPPED',
                                  style: ArenaText.ui(
                                    size: 9.5,
                                    weight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                    color: ArenaColors.creamMuted,
                                    height: 1.0,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  preset.name,
                                  style: ArenaText.display(
                                    size: 18,
                                    weight: FontWeight.w900,
                                    color: preset.accent,
                                    fontStyle: FontStyle.italic,
                                    height: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.check_circle_rounded,
                            color: ArenaColors.emerald,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  );
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(10),
                decoration: ShapeDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      preset.accent.withValues(alpha: active ? 0.28 : 0.10),
                      ArenaColors.panel.withValues(alpha: 0.95),
                    ],
                  ),
                  shape: BeveledRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: active
                          ? preset.accent
                          : ArenaColors.cream.withValues(alpha: 0.14),
                      width: active ? 2.0 : 1.0,
                    ),
                  ),
                  shadows: active
                      ? [
                          BoxShadow(
                            color: preset.accent.withValues(alpha: 0.36),
                            blurRadius: 16,
                          ),
                        ]
                      : const [],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: ShapeDecoration(
                            shape: BeveledRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(
                                color: preset.accent.withValues(alpha: active ? 1.0 : 0.45),
                                width: 1.5,
                              ),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: ArenaAvatarArt(
                            preset: preset,
                            size: 56,
                            circular: false,
                          ),
                        ),
                        if (active)
                          Positioned(
                            right: -5,
                            top: -5,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: ArenaColors.emerald,
                                shape: BoxShape.circle,
                                border: Border.all(color: ArenaColors.ink, width: 1.5),
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                size: 12,
                                color: ArenaColors.ink,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      preset.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ArenaText.display(
                        size: 14,
                        weight: FontWeight.w900,
                        color: active ? preset.accent : ArenaColors.cream,
                        letterSpacing: 0.7,
                        fontStyle: FontStyle.italic,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
