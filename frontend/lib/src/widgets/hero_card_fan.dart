import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'arena_fx.dart';

/// High-Energy Esports Card Arena hero card fan: 7 fanned obsidian/amber/teal
/// trimmed cards bursting outward behind a tilted molten-amber `10♠` card.
class HeroCardFan extends StatefulWidget {
  const HeroCardFan({super.key, required this.pulse});

  final Animation<double> pulse;

  @override
  State<HeroCardFan> createState() => _HeroCardFanState();
}

class _HeroCardFanState extends State<HeroCardFan>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fanCtrl;

  static const _fan = [
    ('Q', '♣', true, false, ArenaColors.emerald),
    ('J', '♠', false, false, ArenaColors.gold),
    ('K', '♠', false, false, ArenaColors.emerald),
    ('Q', '♦', false, true, ArenaColors.ruby),
    ('K', '♦', false, true, ArenaColors.gold),
    ('K', '♥', true, true, ArenaColors.ruby),
    ('A', '♦', true, true, ArenaColors.gold),
  ];

  @override
  void initState() {
    super.initState();
    _fanCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 980),
    )..forward();
  }

  @override
  void dispose() {
    _fanCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fanWidth = math.min(constraints.maxWidth, 420.0);
        final cardW = fanWidth * 0.175;
        final heroW = cardW * 1.82;
        final heroH = heroW * 1.40;
        final height = heroH + 86;

        return SizedBox(
          width: fanWidth,
          height: height,
          child: RepaintBoundary(
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Dual amber / electric-teal arena spotlight behind the fan
                Container(
                  width: fanWidth * 0.96,
                  height: height * 0.86,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        ArenaColors.gold.withValues(alpha: 0.28),
                        ArenaColors.emerald.withValues(alpha: 0.14),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.50, 1.0],
                    ),
                  ),
                ),
                const Positioned.fill(child: SparkleField()),
                AnimatedBuilder(
                  animation: _fanCtrl,
                  builder: (context, _) {
                    final cards = <Widget>[];
                    for (var i = 0; i < _fan.length; i++) {
                      final (rank, suit, face, red, accent) = _fan[i];
                      final interval = Interval(
                        i * 0.055,
                        0.44 + i * 0.055,
                        curve: Curves.easeOutCubic,
                      );
                      final t = interval.transform(_fanCtrl.value);
                      final angleDeg = -34 + i * 11.3;
                      final angle = angleDeg * math.pi / 180;
                      final target = Offset(
                        math.sin(angle) * (fanWidth * 0.42),
                        (1 - math.cos(angle)) * 108 + 8,
                      );
                      final offset = Offset.lerp(
                        const Offset(0, 72),
                        target,
                        t,
                      )!;
                      cards.add(
                        Positioned(
                          top: 8,
                          child: Opacity(
                            opacity: t.clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: offset,
                              child: Transform.rotate(
                                angle: angle * t,
                                child: _MiniCard(
                                  rank: rank,
                                  suit: suit,
                                  faceUp: face,
                                  red: red,
                                  accent: accent,
                                  width: cardW,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    final heroT = const Interval(
                      0.46,
                      0.90,
                      curve: Curves.easeOutBack,
                    ).transform(_fanCtrl.value);

                    cards.add(
                      Positioned(
                        top: 38,
                        child: Opacity(
                          opacity: heroT.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(0, 32 * (1 - heroT)),
                            child: Transform.rotate(
                              angle: -0.055 * heroT,
                              child: Transform.scale(
                                scale: 0.70 + 0.30 * heroT,
                                child: AnimatedBuilder(
                                  animation: widget.pulse,
                                  builder: (context, child) {
                                    final p = Curves.easeInOut.transform(
                                      widget.pulse.value,
                                    );
                                    return Transform.scale(
                                      scale: 1.0 + 0.025 * p,
                                      child: Container(
                                        decoration: ShapeDecoration(
                                          shape: BeveledRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          shadows: [
                                            BoxShadow(
                                              color: ArenaColors.gold
                                                  .withValues(
                                                alpha: 0.42 + 0.28 * p,
                                              ),
                                              blurRadius: 30 + 18 * p,
                                              spreadRadius: 1 + 3 * p,
                                            ),
                                            BoxShadow(
                                              color: ArenaColors.emerald
                                                  .withValues(alpha: 0.18),
                                              blurRadius: 24,
                                              offset: const Offset(10, 10),
                                            ),
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.76),
                                              blurRadius: 22,
                                              offset: const Offset(0, 14),
                                            ),
                                          ],
                                        ),
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: ClipPath(
                                    clipper: ShapeBorderClipper(
                                      shape: BeveledRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: ArenaShimmer(
                                      borderRadius: 6,
                                      intensity: 0.42,
                                      period:
                                          const Duration(milliseconds: 2400),
                                      child: _HeroTenCard(width: heroW),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                    return Stack(alignment: Alignment.center, children: cards);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({
    required this.rank,
    required this.suit,
    required this.faceUp,
    required this.red,
    required this.accent,
    required this.width,
  });

  final String rank;
  final String suit;
  final bool faceUp;
  final bool red;
  final Color accent;
  final double width;

  @override
  Widget build(BuildContext context) {
    final height = width * 1.40;
    final pip = red ? ArenaColors.ruby : ArenaColors.pipBlack;

    if (!faceUp) {
      return Container(
        width: width,
        height: height,
        decoration: ShapeDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              ArenaColors.panelElevated,
              ArenaColors.inkSoft,
            ],
          ),
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(7),
            side: BorderSide(
              color: accent.withValues(alpha: 0.85),
              width: 1.5,
            ),
          ),
          shadows: [
            BoxShadow(
              color: accent.withValues(alpha: 0.25),
              blurRadius: 12,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.65),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Stack(
          children: [
            Center(
              child: Transform.rotate(
                angle: math.pi / 4,
                child: Container(
                  width: width * 0.42,
                  height: width * 0.42,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: accent.withValues(alpha: 0.72),
                      width: 1.2,
                    ),
                    color: accent.withValues(alpha: 0.14),
                  ),
                ),
              ),
            ),
            Center(
              child: Text(
                suit,
                style: TextStyle(
                  fontSize: width * 0.34,
                  color: accent.withValues(alpha: 0.9),
                  height: 1,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: width,
      height: height,
      decoration: ShapeDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ArenaColors.cardWhite, ArenaColors.cardShade],
        ),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(7),
          side: BorderSide(
            color: accent.withValues(alpha: 0.62),
            width: 1.2,
          ),
        ),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.52),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: 5,
            top: 4,
            child: Column(
              children: [
                Text(
                  rank,
                  style: ArenaText.display(
                    size: width * 0.28,
                    weight: FontWeight.w900,
                    height: 1,
                    color: pip,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                Text(
                  suit,
                  style: TextStyle(
                    fontSize: width * 0.20,
                    height: 1.0,
                    color: pip,
                  ),
                ),
              ],
            ),
          ),
          Center(
            child: Text(
              suit,
              style: TextStyle(
                fontSize: width * 0.48,
                color: pip.withValues(alpha: 0.92),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroTenCard extends StatelessWidget {
  const _HeroTenCard({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final height = width * 1.40;
    const ink = Color(0xFF0A0F1A);
    return Container(
      width: width,
      height: height,
      decoration: ShapeDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ArenaColors.goldHighlight,
            ArenaColors.goldSoft,
            ArenaColors.gold,
            Color(0xFFFF4D1A),
          ],
        ),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: ArenaColors.goldHighlight, width: 2.0),
        ),
      ),
      child: Stack(
        children: [
          // Bold dark diagonal slash cutting across the card face
          Positioned.fill(
            child: CustomPaint(painter: _CardSlashPainter()),
          ),
          // Inner chamfer frame
          Positioned.fill(
            child: Container(
              margin: const EdgeInsets.all(6),
              decoration: ShapeDecoration(
                shape: BeveledRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                    color: ink.withValues(alpha: 0.42),
                    width: 1.2,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 13,
            top: 11,
            child: Column(
              children: [
                Text(
                  '10',
                  style: ArenaText.display(
                    size: width * 0.24,
                    weight: FontWeight.w900,
                    height: 0.95,
                    color: ink,
                    letterSpacing: -0.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                Text('♠',
                    style: TextStyle(
                        fontSize: width * 0.14, color: ink, height: 1.0)),
              ],
            ),
          ),
          Positioned(
            right: 11,
            top: 10,
            child: Text(
              '♠',
              style: TextStyle(fontSize: width * 0.17, color: ink),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '♠',
                  style: TextStyle(
                    fontSize: width * 0.24,
                    color: ink.withValues(alpha: 0.88),
                    height: 1.0,
                  ),
                ),
                Text(
                  '10',
                  style: ArenaText.display(
                    size: width * 0.56,
                    weight: FontWeight.w900,
                    height: 0.92,
                    color: ink,
                    letterSpacing: -2.0,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                Text(
                  '♠',
                  style: TextStyle(
                    fontSize: width * 0.24,
                    color: ink.withValues(alpha: 0.88),
                    height: 1.0,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 13,
            bottom: 11,
            child: Transform.rotate(
              angle: math.pi,
              child: Column(
                children: [
                  Text(
                    '10',
                    style: ArenaText.display(
                      size: width * 0.24,
                      weight: FontWeight.w900,
                      height: 0.95,
                      color: ink,
                      letterSpacing: -0.5,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  Text('♠',
                      style: TextStyle(
                          fontSize: width * 0.14, color: ink, height: 1.0)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardSlashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final slash = Path()
      ..moveTo(size.width * 0.65, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width * 0.35, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      slash,
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );
    canvas.drawLine(
      Offset(size.width * 0.65, 0),
      Offset(0, size.height),
      Paint()
        ..color = ArenaColors.emerald.withValues(alpha: 0.45)
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SparkleField extends StatefulWidget {
  const SparkleField({super.key});

  @override
  State<SparkleField> createState() => _SparkleFieldState();
}

class _SparkleFieldState extends State<SparkleField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) =>
          CustomPaint(painter: _SparklePainter(_ctrl.value), willChange: true),
    );
  }
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.progress);
  final double progress;

  static double _frac(double v) => v - v.floor();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 20; i++) {
      final x = _frac(math.sin(i * 12.9898) * 43758.5453) * size.width;
      final speed = 0.14 + _frac(math.sin(i * 78.233) * 12543.21) * 0.22;
      final rise = (i * 0.0618 + progress * speed) % 1.0;
      final y = size.height * (1 - rise);
      final fade = math.sin(math.pi * rise);
      final twinkle =
          0.55 + 0.45 * math.sin((progress * 10 + i * 1.7) * math.pi);
      final alpha = (0.85 * fade * twinkle).clamp(0.0, 1.0);
      if (alpha < 0.04) continue;
      final r = 1.6 + (i % 3) * 1.1;
      paint.color = (i % 3 == 0
              ? ArenaColors.goldSoft
              : (i % 3 == 1 ? ArenaColors.emerald : ArenaColors.ruby))
          .withValues(alpha: alpha);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(math.pi / 4);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: r, height: r * 2.2), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.progress != progress;
}

class GlowPulse extends StatefulWidget {
  const GlowPulse({super.key, required this.child});
  final Widget child;

  @override
  State<GlowPulse> createState() => _GlowPulseState();
}

class _GlowPulseState extends State<GlowPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_ctrl.value);
        return Container(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: ArenaColors.gold.withValues(alpha: 0.22 + 0.26 * t),
                blurRadius: 18 + 16 * t,
                spreadRadius: 0.5 + 2.0 * t,
              ),
            ],
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
