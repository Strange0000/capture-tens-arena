import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/ambient_motion.dart';
import '../widgets/royal_widgets.dart';

class ReplayScreen extends StatelessWidget {
  const ReplayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const entries = [
      _ReplayEntry(
        title: 'Bot Match — Hard',
        subtitle: 'Spades trump · Team A won · 13 tricks',
        duration: '4m 12s',
        won: true,
      ),
      _ReplayEntry(
        title: 'Ranked Match',
        subtitle: 'Hearts trump · Team B won · 13 tricks',
        duration: '6m 08s',
        won: false,
      ),
      _ReplayEntry(
        title: 'Bot Match — Medium',
        subtitle: 'Clubs trump · Team A won · 13 tricks',
        duration: '5m 30s',
        won: true,
      ),
    ];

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
            'MATCH ARCHIVE',
            style: ArenaText.display(
              size: 24,
              weight: FontWeight.w900,
              color: ArenaColors.emerald,
              letterSpacing: 1.4,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ),
      body: RoyalBackground(
        showDiagonalSplit: true,
        motionIntensity: 0.72,
        child: Stack(
          children: [
            const Positioned.fill(
              child: KineticWatermarkTen(
                text: 'LOG',
                alignment: Alignment(1.06, -0.35),
                fontSize: 300,
                angle: -0.14,
                color: ArenaColors.emerald,
                opacity: 0.045,
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: entries.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: ShapeDecoration(
                                  color: ArenaColors.panelLight,
                                  shape: BeveledRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(
                                      color: ArenaColors.emerald.withValues(alpha: 0.45),
                                    ),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.history_toggle_off_rounded,
                                  size: 48,
                                  color: ArenaColors.emerald,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                'NO REPLAYS YET',
                                style: ArenaText.display(
                                  color: ArenaColors.cream,
                                  size: 24,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Finish a match to review it here.',
                                style: ArenaText.ui(
                                  color: ArenaColors.creamMuted,
                                  size: 13.5,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 36),
                          itemCount: entries.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) =>
                              _ReplayTile(entry: entries[index]),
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

class _ReplayEntry {
  const _ReplayEntry({
    required this.title,
    required this.subtitle,
    required this.duration,
    required this.won,
  });

  final String title;
  final String subtitle;
  final String duration;
  final bool won;
}

class _ReplayTile extends StatefulWidget {
  const _ReplayTile({required this.entry});
  final _ReplayEntry entry;

  @override
  State<_ReplayTile> createState() => _ReplayTileState();
}

class _ReplayTileState extends State<_ReplayTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final winColor = widget.entry.won ? ArenaColors.emerald : ArenaColors.ruby;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Replay playback coming soon.')),
          );
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          transform: Matrix4.translationValues(0, _hovered ? -2 : 0, 0),
          decoration: ShapeDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                winColor.withValues(alpha: _hovered ? 0.18 : 0.10),
                ArenaColors.panel.withValues(alpha: 0.94),
              ],
            ),
            shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: _hovered
                    ? winColor
                    : winColor.withValues(alpha: 0.42),
                width: _hovered ? 1.5 : 1.1,
              ),
            ),
            shadows: _hovered
                ? [
                    BoxShadow(
                      color: winColor.withValues(alpha: 0.25),
                      blurRadius: 20,
                    ),
                  ]
                : const [],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 46,
                  color: winColor,
                ),
                const SizedBox(width: 14),
                Container(
                  width: 46,
                  height: 46,
                  decoration: ShapeDecoration(
                    color: winColor.withValues(alpha: 0.16),
                    shape: BeveledRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: winColor, width: 1.2),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    widget.entry.won
                        ? Icons.emoji_events_rounded
                        : Icons.replay_rounded,
                    color: winColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.entry.title.toUpperCase(),
                        style: ArenaText.display(
                          weight: FontWeight.w900,
                          size: 20,
                          color: ArenaColors.cream,
                          letterSpacing: 0.8,
                          fontStyle: FontStyle.italic,
                          height: 1.0,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Transform(
                            transform: Matrix4.skewX(-0.2),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              color: winColor.withValues(alpha: 0.22),
                              child: Transform(
                                transform: Matrix4.skewX(0.2),
                                child: Text(
                                  widget.entry.won ? 'WIN' : 'LOSS',
                                  style: ArenaText.ui(
                                    color: winColor,
                                    size: 10,
                                    weight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.entry.subtitle,
                              style: ArenaText.ui(
                                color: ArenaColors.creamMuted,
                                size: 11.5,
                                weight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Icon(
                      Icons.play_arrow_rounded,
                      color: ArenaColors.goldSoft,
                      size: 28,
                    ),
                    Text(
                      widget.entry.duration,
                      style: ArenaText.ui(
                        color: ArenaColors.creamMuted,
                        size: 10.5,
                        tabular: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
