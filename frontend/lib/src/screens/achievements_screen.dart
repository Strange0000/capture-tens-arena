import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/ambient_motion.dart';
import '../widgets/royal_widgets.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  List<Map<String, dynamic>> _achievements = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAchievements();
  }

  Future<void> _loadAchievements() async {
    final app = context.read<AppState>();
    try {
      final data = await app.auth.fetchAchievements(app.token!);
      if (mounted) {
        setState(() {
          _achievements = data;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = _achievements.where((a) => a['unlocked'] == true).length;
    final total = _achievements.length;
    final pct = total > 0 ? ((unlocked / total) * 100).round() : 0;
    final sw = MediaQuery.sizeOf(context).width;
    final cols = sw >= 900 ? 4 : (sw >= 560 ? 3 : 2);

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
            'TROPHY VAULT',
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
                text: 'WIN',
                alignment: Alignment(1.06, -0.35),
                fontSize: 300,
                angle: -0.14,
                color: ArenaColors.gold,
                opacity: 0.045,
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: _loading
                      ? const Center(
                          child: CircularProgressIndicator(color: ArenaColors.gold),
                        )
                      : Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                              child: RoyalPanel(
                                borderRadius: 12,
                                accentColor: ArenaColors.gold,
                                padding: const EdgeInsets.all(18),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 54,
                                      height: 54,
                                      decoration: ShapeDecoration(
                                        gradient: ArenaColors.goldGradient,
                                        shape: BeveledRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        shadows: [
                                          BoxShadow(
                                            color: ArenaColors.gold.withValues(alpha: 0.42),
                                            blurRadius: 18,
                                          ),
                                        ],
                                      ),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.emoji_events_rounded,
                                        color: ArenaColors.ink,
                                        size: 30,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                '$unlocked / $total UNLOCKED',
                                                style: ArenaText.display(
                                                  size: 22,
                                                  weight: FontWeight.w900,
                                                  color: ArenaColors.cream,
                                                  letterSpacing: 0.9,
                                                  fontStyle: FontStyle.italic,
                                                ),
                                              ),
                                              const Spacer(),
                                              Text(
                                                '$pct%',
                                                style: ArenaText.display(
                                                  size: 22,
                                                  weight: FontWeight.w900,
                                                  color: ArenaColors.emerald,
                                                  fontStyle: FontStyle.italic,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Transform(
                                            transform: Matrix4.skewX(-0.24),
                                            child: Container(
                                              height: 9,
                                              decoration: BoxDecoration(
                                                color: ArenaColors.ink.withValues(alpha: 0.78),
                                                border: Border.all(
                                                  color: ArenaColors.cream.withValues(alpha: 0.14),
                                                ),
                                              ),
                                              alignment: Alignment.centerLeft,
                                              child: FractionallySizedBox(
                                                widthFactor: total > 0
                                                    ? (unlocked / total).clamp(0.02, 1.0)
                                                    : 0.02,
                                                child: Container(
                                                  decoration: const BoxDecoration(
                                                    gradient: LinearGradient(
                                                      colors: [ArenaColors.gold, ArenaColors.emerald],
                                                    ),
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
                            ),
                            Expanded(
                              child: _achievements.isEmpty
                                  ? Center(
                                      child: Text(
                                        'Play matches to unlock your first trophy.',
                                        style: ArenaText.ui(
                                          color: ArenaColors.creamMuted,
                                          size: 14,
                                        ),
                                      ),
                                    )
                                  : GridView.builder(
                                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 36),
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: cols,
                                        mainAxisSpacing: 12,
                                        crossAxisSpacing: 12,
                                        childAspectRatio: 0.96,
                                      ),
                                      itemCount: _achievements.length,
                                      itemBuilder: (context, index) {
                                        final a = _achievements[index];
                                        return _AchievementTile(
                                          icon: a['icon'] ?? '🏅',
                                          name: a['name'] ?? 'Unknown',
                                          description: a['description'] ?? '',
                                          unlocked: a['unlocked'] == true,
                                        );
                                      },
                                    ),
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

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({
    required this.icon,
    required this.name,
    required this.description,
    required this.unlocked,
  });

  final String icon;
  final String name;
  final String description;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final accent = unlocked ? ArenaColors.gold : ArenaColors.creamMuted;
    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: ArenaColors.panel,
            shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: accent.withValues(alpha: unlocked ? 0.72 : 0.30),
                width: 1.5,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  icon,
                  style: TextStyle(
                    fontSize: 52,
                    color: unlocked ? null : ArenaColors.creamMuted,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  name.toUpperCase(),
                  style: ArenaText.display(
                    color: unlocked ? ArenaColors.goldHighlight : ArenaColors.creamMuted,
                    size: 22,
                    fontStyle: FontStyle.italic,
                    letterSpacing: 0.8,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  style: ArenaText.ui(
                    color: ArenaColors.creamMuted,
                    size: 13.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    border: Border.all(color: accent.withValues(alpha: 0.55)),
                  ),
                  child: Text(
                    unlocked ? 'UNLOCKED' : 'LOCKED',
                    style: ArenaText.ui(
                      color: accent,
                      size: 10.5,
                      weight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: ShapeDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: unlocked
                ? [
                    ArenaColors.gold.withValues(alpha: 0.18),
                    ArenaColors.panelElevated.withValues(alpha: 0.94),
                  ]
                : [
                    ArenaColors.panel.withValues(alpha: 0.80),
                    ArenaColors.inkSoft.withValues(alpha: 0.85),
                  ],
          ),
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: unlocked
                  ? ArenaColors.gold.withValues(alpha: 0.72)
                  : ArenaColors.cream.withValues(alpha: 0.12),
              width: unlocked ? 1.5 : 1.0,
            ),
          ),
          shadows: unlocked
              ? [
                  BoxShadow(
                    color: ArenaColors.gold.withValues(alpha: 0.22),
                    blurRadius: 18,
                  ),
                ]
              : const [],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Opacity(
              opacity: unlocked ? 1.0 : 0.32,
              child: Text(icon, style: const TextStyle(fontSize: 38)),
            ),
            const SizedBox(height: 10),
            Text(
              name.toUpperCase(),
              style: ArenaText.display(
                color: unlocked
                    ? ArenaColors.cream
                    : ArenaColors.creamMuted.withValues(alpha: 0.65),
                size: 16,
                weight: FontWeight.w900,
                fontStyle: FontStyle.italic,
                letterSpacing: 0.6,
                height: 1.0,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              color: accent.withValues(alpha: unlocked ? 0.20 : 0.08),
              child: Text(
                unlocked ? 'UNLOCKED' : 'LOCKED',
                style: ArenaText.ui(
                  size: 8.5,
                  weight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
