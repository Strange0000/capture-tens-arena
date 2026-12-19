import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// High-Energy Esports Card Arena motion graphics layer.
///
/// Renders diagonal amber-and-teal volumetric light slashes, drifting sharp
/// geometric energy shards, subtle tactical grid lines, and huge kinetic
/// background watermark typography (`10`) — one repeating controller, zero
/// widget churn, 100% GPU-friendly `CustomPainter`.
class AmbientSalonMotion extends StatefulWidget {
  const AmbientSalonMotion({
    super.key,
    this.showLightRays = true,
    this.showDust = true,
    this.showDiagonalSplit = false,
    this.showGrid = true,
    this.intensity = 1.0,
    this.particleCount = 26,
    this.mouseParallax = Offset.zero,
  });

  final bool showLightRays;
  final bool showDust;
  final bool showDiagonalSplit;
  final bool showGrid;
  final double intensity;
  final int particleCount;
  final Offset mouseParallax;

  @override
  State<AmbientSalonMotion> createState() => _AmbientSalonMotionState();
}

class _AmbientSalonMotionState extends State<AmbientSalonMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) => CustomPaint(
            willChange: true,
            painter: _EsportsArenaPainter(
              t: _ctrl.value,
              showLightRays: widget.showLightRays,
              showDust: widget.showDust,
              showDiagonalSplit: widget.showDiagonalSplit,
              showGrid: widget.showGrid,
              intensity: widget.intensity,
              particleCount: widget.particleCount,
              parallax: widget.mouseParallax,
            ),
          ),
        ),
      ),
    );
  }
}

class _EsportsArenaPainter extends CustomPainter {
  _EsportsArenaPainter({
    required this.t,
    required this.showLightRays,
    required this.showDust,
    required this.showDiagonalSplit,
    required this.showGrid,
    required this.intensity,
    required this.particleCount,
    required this.parallax,
  });

  final double t;
  final bool showLightRays;
  final bool showDust;
  final bool showDiagonalSplit;
  final bool showGrid;
  final double intensity;
  final int particleCount;
  final Offset parallax;

  static double _hash(int seed, double salt) {
    final v = math.sin(seed * 12.9898 + salt * 78.233) * 43758.5453;
    return v - v.floor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final twoPi = math.pi * 2;
    final px = parallax.dx * 18.0;
    final py = parallax.dy * 12.0;

    // 1) Optional bold diagonal split-screen slash plane (Valorant / Snap vibe)
    if (showDiagonalSplit) {
      final splitShift = px * 0.6;
      final splitPath = Path()
        ..moveTo(size.width * 0.54 + splitShift, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width * 0.36 + splitShift, size.height)
        ..close();
      final splitPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ArenaColors.gold.withValues(alpha: 0.14 * intensity),
            ArenaColors.surface.withValues(alpha: 0.72),
            ArenaColors.emerald.withValues(alpha: 0.10 * intensity),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawPath(splitPath, splitPaint);

      // Razor-sharp kinetic slash line along the seam
      final slashPaint = Paint()
        ..strokeWidth = 2.0
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            ArenaColors.gold.withValues(alpha: 0.65 * intensity),
            ArenaColors.emerald.withValues(alpha: 0.55 * intensity),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawLine(
        Offset(size.width * 0.54 + splitShift, 0),
        Offset(size.width * 0.36 + splitShift, size.height),
        slashPaint,
      );
    }

    // 2) Subtle angled tactical grid lines
    if (showGrid) {
      final gridPaint = Paint()
        ..color = ArenaColors.cream.withValues(alpha: 0.032 * intensity)
        ..strokeWidth = 1.0;
      const step = 76.0;
      final drift = (t * step) % step;
      for (double x = -size.height; x < size.width + size.height; x += step) {
        canvas.drawLine(
          Offset(x + drift * 0.25, 0),
          Offset(x - size.height * 0.38 + drift * 0.25, size.height),
          gridPaint,
        );
      }
    }

    // 3) Diagonal Amber (top-left) & Electric Teal (bottom-right) volumetric beams
    if (showLightRays) {
      final sway = math.sin(t * twoPi) * 0.04;
      final amberBeam = Path()
        ..moveTo(-40 + px * 0.4, -20)
        ..lineTo(size.width * (0.44 + sway) + px * 0.4, -20)
        ..lineTo(size.width * (0.12 + sway), size.height * 0.92)
        ..lineTo(-80, size.height * 0.45)
        ..close();
      canvas.drawPath(
        amberBeam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              ArenaColors.gold.withValues(alpha: 0.16 * intensity),
              ArenaColors.goldDeep.withValues(alpha: 0.06 * intensity),
              Colors.transparent,
            ],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );

      final tealBeam = Path()
        ..moveTo(size.width + 60, size.height * 0.18)
        ..lineTo(size.width + 60, size.height + 30)
        ..lineTo(size.width * (0.42 - sway) - px * 0.4, size.height + 30)
        ..lineTo(size.width * (0.76 - sway), size.height * 0.12)
        ..close();
      canvas.drawPath(
        tealBeam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomRight,
            end: Alignment.topLeft,
            colors: [
              ArenaColors.emerald.withValues(alpha: 0.15 * intensity),
              ArenaColors.emeraldDeep.withValues(alpha: 0.05 * intensity),
              Colors.transparent,
            ],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );
    }

    // 4) Flying angled energy shards & sparks (Amber, Teal, Crimson)
    if (showDust) {
      final paint = Paint()..style = PaintingStyle.fill;
      for (var i = 0; i < particleCount; i++) {
        final depth = 0.45 + _hash(i, 1.3) * 0.9;
        final baseX = _hash(i, 2.7) * size.width;
        final baseY = _hash(i, 4.1);
        final speed = (0.06 + _hash(i, 5.9) * 0.12) * depth;
        final rise = (baseY + t * speed * 3.5) % 1.0;

        // Kinetic diagonal upward sweep
        final x = (baseX + rise * 90.0 * depth + px * depth) % (size.width + 24) - 12;
        final y = size.height * (1.0 - rise) + py * depth * 0.5;
        final fade = math.sin(math.pi * rise).clamp(0.0, 1.0);
        final alpha = (0.58 * fade * intensity).clamp(0.0, 0.8);
        if (alpha < 0.03) continue;

        final color = i % 3 == 0
            ? ArenaColors.goldSoft
            : (i % 3 == 1 ? ArenaColors.emerald : ArenaColors.ruby);
        paint.color = color.withValues(alpha: alpha);

        final r = (2.0 + _hash(i, 7.2) * 3.2) * depth;
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(-0.45 + t * twoPi * (i.isEven ? 0.5 : -0.5));
        if (i % 4 == 0) {
          // Sharp diagonal speed streak
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: r * 5.0, height: 1.4), paint);
        } else {
          // Faceted shard diamond
          final shard = Path()
            ..moveTo(0, -r * 1.4)
            ..lineTo(r * 0.65, 0)
            ..lineTo(0, r * 1.4)
            ..lineTo(-r * 0.65, 0)
            ..close();
          canvas.drawPath(shard, paint);
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_EsportsArenaPainter old) =>
      old.t != t ||
      old.parallax != parallax ||
      old.intensity != intensity ||
      old.showDiagonalSplit != showDiagonalSplit ||
      old.showLightRays != showLightRays ||
      old.showDust != showDust;
}

/// Oversized, tilted, edge-bleeding `10` graphic watermark for dramatic depth.
class KineticWatermarkTen extends StatelessWidget {
  const KineticWatermarkTen({
    super.key,
    this.text = '10',
    this.alignment = Alignment.centerLeft,
    this.fontSize = 360,
    this.angle = -0.14,
    this.color = ArenaColors.gold,
    this.opacity = 0.055,
  });

  final String text;
  final Alignment alignment;
  final double fontSize;
  final double angle;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: alignment,
        child: Transform.rotate(
          angle: angle,
          child: Text(
            text,
            style: ArenaText.display(
              size: fontSize,
              weight: FontWeight.w900,
              color: color.withValues(alpha: opacity),
              letterSpacing: -14,
              height: 0.85,
              fontStyle: FontStyle.italic,
            ).copyWith(decoration: TextDecoration.none),
          ),
        ),
      ),
    );
  }
}

/// Orbiting angled tactical cards for the match loader.
class OrbitingCardsRing extends StatefulWidget {
  const OrbitingCardsRing({
    super.key,
    required this.radiusX,
    this.radiusY,
    this.cardCount = 4,
    this.cardWidth = 30,
    this.period = const Duration(seconds: 6),
    this.opacity = 0.90,
  });

  final double radiusX;
  final double? radiusY;
  final int cardCount;
  final double cardWidth;
  final Duration period;
  final double opacity;

  @override
  State<OrbitingCardsRing> createState() => _OrbitingCardsRingState();
}

class _OrbitingCardsRingState extends State<OrbitingCardsRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.period)..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ry = widget.radiusY ?? widget.radiusX * 0.42;
    final cardH = widget.cardWidth * 1.42;
    final totalW = widget.radiusX * 2 + widget.cardWidth + 16;
    final totalH = ry * 2 + cardH + 16;

    return RepaintBoundary(
      child: IgnorePointer(
        child: SizedBox(
          width: totalW,
          height: totalH,
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final items = <Widget>[];
              const accents = [
                ArenaColors.gold,
                ArenaColors.ruby,
                ArenaColors.emerald,
                ArenaColors.goldSoft,
              ];
              const suits = ['♠', '♥', '♦', '♣'];
              for (var i = 0; i < widget.cardCount; i++) {
                final angle = _ctrl.value * math.pi * 2 +
                    (i / widget.cardCount) * math.pi * 2;
                final dx = math.cos(angle) * widget.radiusX;
                final dy = math.sin(angle) * ry;
                final depth = (math.sin(angle) + 1.0) / 2.0;
                final scale = 0.7 + depth * 0.42;
                final alpha =
                    (widget.opacity * (0.4 + depth * 0.6)).clamp(0.0, 1.0);
                final accent = accents[i % 4];
                items.add(
                  Transform.translate(
                    offset: Offset(dx, dy),
                    child: Transform.rotate(
                      angle: math.cos(angle) * 0.30,
                      child: Transform.scale(
                        scale: scale,
                        child: Opacity(
                          opacity: alpha,
                          child: Container(
                            width: widget.cardWidth,
                            height: cardH,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  accent,
                                  ArenaColors.panel,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: ArenaColors.cream.withValues(alpha: 0.8),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.5),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              suits[i % 4],
                              style: TextStyle(
                                fontSize: widget.cardWidth * 0.56,
                                color: ArenaColors.cream,
                                height: 1.0,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }
              return Stack(alignment: Alignment.center, children: items);
            },
          ),
        ),
      ),
    );
  }
}

/// Decorative floating angled 10-card silhouettes on outer screen edges.
class DriftingCornerCards extends StatefulWidget {
  const DriftingCornerCards({super.key, this.opacity = 0.28});
  final double opacity;

  @override
  State<DriftingCornerCards> createState() => _DriftingCornerCardsState();
}

class _DriftingCornerCardsState extends State<DriftingCornerCards>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 560) return const SizedBox.shrink();
            return AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final v = Curves.easeInOut.transform(_ctrl.value);
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;
                return Stack(
                  children: [
                    Positioned(
                      left: w * 0.03,
                      top: h * 0.12 + (v - 0.5) * 28,
                      child: Transform.rotate(
                        angle: -0.32 + (v - 0.5) * 0.08,
                        child: _SlashCard(
                          suit: '♠',
                          accent: ArenaColors.gold,
                          opacity: widget.opacity,
                        ),
                      ),
                    ),
                    Positioned(
                      right: w * 0.03,
                      bottom: h * 0.12 + (v - 0.5) * 26,
                      child: Transform.rotate(
                        angle: 0.26 - (v - 0.5) * 0.08,
                        child: _SlashCard(
                          suit: '♥',
                          accent: ArenaColors.ruby,
                          opacity: widget.opacity,
                        ),
                      ),
                    ),
                    Positioned(
                      right: w * 0.06,
                      top: h * 0.10 - (v - 0.5) * 22,
                      child: Transform.rotate(
                        angle: 0.18 + (v - 0.5) * 0.06,
                        child: _SlashCard(
                          suit: '♦',
                          accent: ArenaColors.emerald,
                          opacity: widget.opacity * 0.78,
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _SlashCard extends StatelessWidget {
  const _SlashCard({
    required this.suit,
    required this.accent,
    required this.opacity,
  });

  final String suit;
  final Color accent;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Container(
        width: 72,
        height: 102,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: 0.26),
              ArenaColors.inkSoft.withValues(alpha: 0.92),
            ],
          ),
          border: Border.all(color: accent, width: 1.5),
          boxShadow: [
            BoxShadow(color: accent.withValues(alpha: 0.3), blurRadius: 20),
          ],
        ),
        padding: const EdgeInsets.all(6),
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: Text(
                '10',
                style: ArenaText.display(
                  size: 16,
                  color: accent,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            Center(
              child: Text(
                suit,
                style: TextStyle(fontSize: 32, color: accent, height: 1.0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Blazing slanted Amber → Electric Teal energy progress bar.
class ShimmerProgressBar extends StatefulWidget {
  const ShimmerProgressBar({
    super.key,
    this.width = 240,
    this.height = 6,
  });

  final double width;
  final double height;

  @override
  State<ShimmerProgressBar> createState() => _ShimmerProgressBarState();
}

class _ShimmerProgressBarState extends State<ShimmerProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Transform(
      transform: Matrix4.skewX(-0.26),
      child: Container(
        width: widget.width,
        height: widget.height,
        color: ArenaColors.cream.withValues(alpha: 0.12),
        clipBehavior: Clip.antiAlias,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final x = -1.4 + _ctrl.value * 2.8;
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(x - 0.65, 0),
                  end: Alignment(x + 0.65, 0),
                  colors: const [
                    Colors.transparent,
                    ArenaColors.goldDeep,
                    ArenaColors.gold,
                    ArenaColors.goldHighlight,
                    ArenaColors.emerald,
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.2, 0.45, 0.65, 0.85, 1.0],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
