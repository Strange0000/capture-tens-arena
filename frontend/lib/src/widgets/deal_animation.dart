import 'dart:math';

import 'package:flutter/material.dart';

import '../services/audio_service.dart';
import '../theme.dart';

/// Velvet Crown riffle-shuffle & curved-arc deal animation.
/// Uses the real emerald-gold filigree card back; tap anywhere to skip.
class DealAnimation extends StatefulWidget {
  const DealAnimation({super.key, required this.onComplete});
  final VoidCallback onComplete;

  @override
  State<DealAnimation> createState() => _DealAnimationState();
}

class _DealAnimationState extends State<DealAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    AudioService.instance.playCardShuffle();
    Future.delayed(const Duration(milliseconds: 650), () {
      if (mounted) AudioService.instance.playCardDeal();
    });
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1850),
    );
    _ctrl.forward().then((_) => _finish());
  }

  void _finish() {
    if (_completed || !mounted) return;
    _completed = true;
    widget.onComplete();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    const cardW = 54.0;
    const cardH = 77.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final t = _ctrl.value;
          final fadeOut =
              t > 0.84 ? ((t - 0.84) / 0.16).clamp(0.0, 1.0) : 0.0;
          final phaseLabel = t < 0.36
              ? 'Shuffling deck…'
              : t < 0.82
                  ? 'Dealing cards…'
                  : 'Good luck!';

          return Opacity(
            opacity: (1.0 - fadeOut).clamp(0.0, 1.0),
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 1.0,
                        colors: [
                          ArenaColors.feltDark.withValues(alpha: 0.72),
                          ArenaColors.ink.withValues(alpha: 0.90),
                        ],
                      ),
                    ),
                  ),
                ),

                // Center spotlight ring
                Center(
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: ArenaColors.gold.withValues(
                            alpha: 0.16 + 0.12 * sin(t * pi * 2),
                          ),
                          blurRadius: 50,
                          spreadRadius: 10,
                        ),
                      ],
                    ),
                  ),
                ),

                // Phase 1: split-and-riffle deck stack
                if (t < 0.56)
                  ...List.generate(6, (i) {
                    final riffleT = (t / 0.38).clamp(0.0, 1.0);
                    final split = sin(riffleT * pi) * (i.isEven ? -22.0 : 22.0);
                    final wobble = sin(riffleT * pi * 6 + i * 0.8) * 3.0 * (1 - riffleT);
                    final lift = i * 2.2;
                    return Positioned(
                      left: size.width / 2 - cardW / 2 + split + wobble,
                      top: size.height / 2 - cardH / 2 - lift,
                      child: Transform.rotate(
                        angle: (i.isEven ? -0.04 : 0.04) * sin(riffleT * pi),
                        child: const _VelvetDeckCard(width: cardW, height: cardH),
                      ),
                    );
                  }),

                // Phase 2: 20 cards whip out on slight arcs to all 4 seats
                if (t >= 0.32)
                  ...List.generate(20, (i) {
                    final dealT =
                        ((t - 0.32 - i * 0.022) / 0.17).clamp(0.0, 1.0);
                    if (dealT <= 0) return const SizedBox.shrink();

                    final eased = Curves.easeOutCubic.transform(dealT);
                    final startX = size.width / 2 - cardW / 2;
                    final startY = size.height / 2 - cardH / 2;

                    final playerIdx = i % 4;
                    final double targetX;
                    final double targetY;
                    final double arcBend;
                    switch (playerIdx) {
                      case 0: // Bottom (You)
                        targetX = startX + ((i ~/ 4) - 2) * 14.0;
                        targetY = size.height - 110;
                        arcBend = -24.0;
                      case 1: // Left
                        targetX = 34;
                        targetY = startY + ((i ~/ 4) - 2) * 8.0;
                        arcBend = -34.0;
                      case 2: // Top (Partner)
                        targetX = startX + ((i ~/ 4) - 2) * 12.0;
                        targetY = 96;
                        arcBend = 24.0;
                      default: // Right
                        targetX = size.width - 88;
                        targetY = startY + ((i ~/ 4) - 2) * 8.0;
                        arcBend = -34.0;
                    }

                    final x = startX + (targetX - startX) * eased;
                    final y = startY +
                        (targetY - startY) * eased +
                        sin(eased * pi) * arcBend;

                    return Positioned(
                      left: x,
                      top: y,
                      child: Opacity(
                        opacity: (1.0 - max(0.0, eased - 0.45) * 1.65)
                            .clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: 1.02 - eased * 0.28,
                          child: Transform.rotate(
                            angle: eased *
                                (playerIdx.isEven ? 0.26 : -0.26) +
                                (i % 3 - 1) * 0.08,
                            child: const _VelvetDeckCard(
                              width: cardW,
                              height: cardH,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),

                // Phase status pill + tap-to-skip hint
                Positioned(
                  bottom: size.height * 0.22,
                  left: 0,
                  right: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: Text(
                          phaseLabel,
                          key: ValueKey(phaseLabel),
                          style: ArenaText.display(
                            size: 19,
                            color: ArenaColors.goldSoft,
                            letterSpacing: 1.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap anywhere to skip',
                        style: ArenaText.ui(
                          size: 11.5,
                          color: ArenaColors.creamMuted.withValues(alpha: 0.6),
                          weight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _VelvetDeckCard extends StatelessWidget {
  const _VelvetDeckCard({required this.width, required this.height});
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: ArenaColors.gold.withValues(alpha: 0.72),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        ArenaAssets.cardBack,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const ColoredBox(color: ArenaColors.felt),
      ),
    );
  }
}
