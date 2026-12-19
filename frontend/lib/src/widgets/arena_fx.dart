import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Velvet Crown signature FX & addictive game-feel primitives.
///
/// Built to keep frame budgets crisp on web & mobile: GPU-friendly
/// Transform / Opacity / CustomPainter animations, proper controller
/// disposal, and zero blocking hit boxes (`IgnorePointer` on overlays).

/// Subtle diagonal champagne-gold sheen that periodically sweeps across
/// a hero button or rare card (`10`s / Power Suit).
class ArenaShimmer extends StatefulWidget {
  const ArenaShimmer({
    super.key,
    required this.child,
    this.period = const Duration(milliseconds: 3400),
    this.intensity = 0.28,
    this.borderRadius = 14.0,
    this.enabled = true,
  });

  final Widget child;
  final Duration period;
  final double intensity;
  final double borderRadius;
  final bool enabled;

  @override
  State<ArenaShimmer> createState() => _ArenaShimmerState();
}

class _ArenaShimmerState extends State<ArenaShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.period);
    if (widget.enabled) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(ArenaShimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.enabled && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (context, _) {
                  // Only sweep during the first 35% of each cycle so it
                  // gleams naturally instead of strobing constantly.
                  final raw = _ctrl.value;
                  if (raw > 0.38) return const SizedBox.shrink();
                  final t = Curves.easeInOut.transform(raw / 0.38);
                  final x = -1.6 + t * 3.2;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(x - 0.35, -1.0),
                        end: Alignment(x + 0.35, 1.0),
                        colors: [
                          Colors.transparent,
                          ArenaColors.goldHighlight
                              .withValues(alpha: widget.intensity),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Damped micro-shake wrapper for impactful moments (10 captured,
/// trump revealed, match won). Increment [triggerCount] to fire once.
class TableShake extends StatefulWidget {
  const TableShake({
    super.key,
    required this.triggerCount,
    required this.child,
    this.amplitude = 5.0,
  });

  final int triggerCount;
  final Widget child;
  final double amplitude;

  @override
  State<TableShake> createState() => _TableShakeState();
}

class _TableShakeState extends State<TableShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void didUpdateWidget(TableShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerCount != oldWidget.triggerCount &&
        widget.triggerCount > 0) {
      _ctrl.forward(from: 0);
    }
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
        if (!_ctrl.isAnimating && _ctrl.value == 0) return child!;
        final t = _ctrl.value;
        final decay = (1.0 - t) * (1.0 - t);
        final dx = math.sin(t * math.pi * 7) * widget.amplitude * decay;
        final dy = math.cos(t * math.pi * 5) * (widget.amplitude * 0.45) * decay;
        return Transform.translate(offset: Offset(dx, dy), child: child);
      },
      child: widget.child,
    );
  }
}

/// Radial golden shockwave burst + metallic diamond confetti particles +
/// floating celebration label (e.g., `+1 TEN!`, `TRUMP!`, `YOUR TRICK!`).
class CaptureBurstOverlay extends StatefulWidget {
  const CaptureBurstOverlay({
    super.key,
    required this.label,
    required this.accentColor,
    required this.onComplete,
    this.sublabel,
    this.isTenCapture = false,
  });

  final String label;
  final String? sublabel;
  final Color accentColor;
  final bool isTenCapture;
  final VoidCallback onComplete;

  @override
  State<CaptureBurstOverlay> createState() => _CaptureBurstOverlayState();
}

class _CaptureBurstOverlayState extends State<CaptureBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.isTenCapture ? 1350 : 950),
    )..forward().then((_) {
        if (mounted) widget.onComplete();
      });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final t = _ctrl.value;
          final ringT = Curves.easeOutCubic.transform((t / 0.55).clamp(0.0, 1.0));
          final ringAlpha = (1.0 - ringT) * (widget.isTenCapture ? 0.9 : 0.55);

          final popT = Curves.easeOutBack.transform((t / 0.25).clamp(0.0, 1.0));
          final exitT = ((t - 0.65) / 0.35).clamp(0.0, 1.0);
          final labelAlpha =
              ((t / 0.12).clamp(0.0, 1.0) * (1.0 - Curves.easeIn.transform(exitT)))
                  .clamp(0.0, 1.0);
          final liftY = -28.0 * Curves.easeOut.transform(t);

          return Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(320, 320),
                painter: _BurstPainter(
                  progress: t,
                  ringT: ringT,
                  ringAlpha: ringAlpha,
                  color: widget.accentColor,
                  count: widget.isTenCapture ? 26 : 12,
                  radiusScale: widget.isTenCapture ? 1.0 : 0.68,
                ),
              ),
              Transform.translate(
                offset: Offset(0, liftY),
                child: Opacity(
                  opacity: labelAlpha,
                  child: Transform.scale(
                    scale: 0.55 + 0.45 * popT,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: widget.isTenCapture ? 22 : 16,
                        vertical: widget.isTenCapture ? 10 : 7,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: widget.isTenCapture
                              ? const [
                                  ArenaColors.panelElevated,
                                  ArenaColors.ink,
                                ]
                              : [
                                  ArenaColors.panelElevated.withValues(alpha: 0.95),
                                  ArenaColors.panel.withValues(alpha: 0.95),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: widget.accentColor,
                          width: widget.isTenCapture ? 2.2 : 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: widget.accentColor
                                .withValues(alpha: widget.isTenCapture ? 0.55 : 0.3),
                            blurRadius: widget.isTenCapture ? 30 : 18,
                            spreadRadius: widget.isTenCapture ? 2 : 0,
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.65),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.label,
                            style: ArenaText.display(
                              size: widget.isTenCapture ? 20 : 14,
                              weight: FontWeight.w900,
                              color: widget.isTenCapture
                                  ? ArenaColors.goldHighlight
                                  : ArenaColors.cream,
                              letterSpacing: 1.6,
                            ),
                          ),
                          if (widget.sublabel != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              widget.sublabel!,
                              style: ArenaText.ui(
                                size: 11.5,
                                weight: FontWeight.w700,
                                color: widget.accentColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({
    required this.progress,
    required this.ringT,
    required this.ringAlpha,
    required this.color,
    required this.count,
    required this.radiusScale,
  });

  final double progress;
  final double ringT;
  final double ringAlpha;
  final Color color;
  final int count;
  final double radiusScale;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Expanding shockwave ring
    if (ringAlpha > 0.01) {
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (5.0 * (1.0 - ringT)).clamp(0.5, 5.0)
        ..color = color.withValues(alpha: ringAlpha);
      canvas.drawCircle(center, 22 + 120 * ringT * radiusScale, ringPaint);

      final innerRingPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (2.2 * (1.0 - ringT)).clamp(0.4, 2.2)
        ..color = ArenaColors.goldHighlight.withValues(alpha: ringAlpha * 0.65);
      canvas.drawCircle(center, 14 + 82 * ringT * radiusScale, innerRingPaint);
    }

    // Radiating diamond sparks
    final pT = Curves.easeOutCubic.transform(progress);
    final fade = (1.0 - progress).clamp(0.0, 1.0);
    final sparkPaint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2 + (i.isEven ? 0.14 : -0.08);
      final speed = (i % 3 == 0 ? 1.15 : (i % 2 == 0 ? 0.85 : 0.62));
      final dist = (18 + 115 * pT * speed) * radiusScale;
      final gravity = 28 * progress * progress;
      final pos = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist + gravity,
      );
      final r = (i % 4 == 0 ? 5.5 : 3.5) * (0.4 + 0.6 * fade);
      sparkPaint.color = (i % 3 == 0 ? ArenaColors.goldHighlight : color)
          .withValues(alpha: (fade * 0.95).clamp(0.0, 1.0));

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle + progress * 2.4);
      final path = Path()
        ..moveTo(0, -r)
        ..lineTo(r * 0.72, 0)
        ..lineTo(0, r)
        ..lineTo(-r * 0.72, 0)
        ..close();
      canvas.drawPath(path, sparkPaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.progress != progress;
}

/// Dramatic brief crest slam across the felt when a Power Suit is declared.
class TrumpRevealStamp extends StatefulWidget {
  const TrumpRevealStamp({
    super.key,
    required this.suit,
    required this.declarerName,
    required this.onComplete,
  });

  final String suit;
  final String declarerName;
  final VoidCallback onComplete;

  @override
  State<TrumpRevealStamp> createState() => _TrumpRevealStampState();
}

class _TrumpRevealStampState extends State<TrumpRevealStamp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    )..forward().then((_) {
        if (mounted) widget.onComplete();
      });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lower = widget.suit.toLowerCase();
    final symbol = switch (lower) {
      'hearts' => '♥',
      'diamonds' => '♦',
      'clubs' => '♣',
      'spades' => '♠',
      _ => '★',
    };
    final isRed = lower == 'hearts' || lower == 'diamonds';
    final suitColor = isRed ? ArenaColors.ruby : ArenaColors.goldHighlight;
    final label = '${widget.suit[0].toUpperCase()}${widget.suit.substring(1).toLowerCase()}';

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final t = _ctrl.value;
          final slamT = Curves.easeOutBack.transform((t / 0.24).clamp(0.0, 1.0));
          final fadeOut = ((t - 0.72) / 0.28).clamp(0.0, 1.0);
          final opacity =
              ((t / 0.1).clamp(0.0, 1.0) * (1.0 - fadeOut)).clamp(0.0, 1.0);
          final scale = 1.9 - 0.9 * slamT;

          return Center(
            child: Opacity(
              opacity: opacity,
              child: Transform.scale(
                scale: scale,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [ArenaColors.panelElevated, ArenaColors.ink],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: ArenaColors.gold, width: 2.2),
                    boxShadow: [
                      BoxShadow(
                        color: ArenaColors.gold.withValues(alpha: 0.45),
                        blurRadius: 36,
                        spreadRadius: 4,
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.7),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        symbol,
                        style: TextStyle(
                          fontSize: 48,
                          color: suitColor,
                          height: 1.0,
                          shadows: [
                            Shadow(
                              color: suitColor.withValues(alpha: 0.65),
                              blurRadius: 18,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$label is Trump',
                        style: ArenaText.display(
                          size: 20,
                          color: ArenaColors.goldHighlight,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Declared by ${widget.declarerName}',
                        style: ArenaText.ui(
                          size: 12,
                          color: ArenaColors.creamMuted,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The signature addictive HUD hook: 4 physical golden `10` coin slots!
///
/// Your Team's captured 10s ignite emerald-gold with a bounce; Opponent
/// 10s ignite ruby-bronze; unclaimed 10s sit recessed in brushed brass
/// outline so every trick crackles with tension ("how many 10s left?").
class FourTensTracker extends StatelessWidget {
  const FourTensTracker({
    super.key,
    required this.myTens,
    required this.oppTens,
    this.compact = false,
  });

  final int myTens;
  final int oppTens;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final myClamped = myTens.clamp(0, 4);
    final oppClamped = oppTens.clamp(0, 4);
    final size = compact ? 22.0 : 26.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(4, (i) {
        final _TenSlotOwner owner;
        if (i < myClamped) {
          owner = _TenSlotOwner.mine;
        } else if (i >= 4 - oppClamped) {
          owner = _TenSlotOwner.opponent;
        } else {
          owner = _TenSlotOwner.unclaimed;
        }
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 2.0 : 3.0),
          child: _TenMedallion(owner: owner, size: size),
        );
      }),
    );
  }
}

enum _TenSlotOwner { unclaimed, mine, opponent }

class _TenMedallion extends StatelessWidget {
  const _TenMedallion({required this.owner, required this.size});

  final _TenSlotOwner owner;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isMine = owner == _TenSlotOwner.mine;
    final isOpp = owner == _TenSlotOwner.opponent;
    final isClaimed = isMine || isOpp;

    return TweenAnimationBuilder<double>(
      key: ValueKey(owner),
      tween: Tween(begin: isClaimed ? 0.55 : 1.0, end: 1.0),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: isMine
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    ArenaColors.goldHighlight,
                    ArenaColors.gold,
                    ArenaColors.emerald,
                  ],
                )
              : isOpp
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFF5A3A3),
                        ArenaColors.ruby,
                        ArenaColors.rubyDeep,
                      ],
                    )
                  : null,
          color: isClaimed ? null : ArenaColors.inkSoft.withValues(alpha: 0.72),
          border: Border.all(
            color: isMine
                ? ArenaColors.goldHighlight
                : isOpp
                    ? ArenaColors.ruby
                    : ArenaColors.gold.withValues(alpha: 0.28),
            width: isClaimed ? 1.5 : 1.0,
          ),
          boxShadow: isMine
              ? [
                  BoxShadow(
                    color: ArenaColors.gold.withValues(alpha: 0.45),
                    blurRadius: 10,
                    spreadRadius: 0.5,
                  ),
                ]
              : isOpp
                  ? [
                      BoxShadow(
                        color: ArenaColors.ruby.withValues(alpha: 0.4),
                        blurRadius: 8,
                      ),
                    ]
                  : null,
        ),
        alignment: Alignment.center,
        child: Text(
          '10',
          style: ArenaText.display(
            size: size * 0.42,
            weight: FontWeight.w900,
            letterSpacing: -0.4,
            height: 1.0,
            color: isMine
                ? ArenaColors.ink
                : isOpp
                    ? ArenaColors.cream
                    : ArenaColors.gold.withValues(alpha: 0.34),
          ),
        ),
      ),
    );
  }
}

/// Tactile press wrapper giving any clickable card/tile a subtle physical
/// scale-down press response without fighting scroll gestures.
class TactileScale extends StatefulWidget {
  const TactileScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.96,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final bool enabled;

  @override
  State<TactileScale> createState() => _TactileScaleState();
}

class _TactileScaleState extends State<TactileScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.enabled && widget.onTap != null
          ? (_) => setState(() => _down = true)
          : null,
      onTapUp: widget.enabled && widget.onTap != null
          ? (_) => setState(() => _down = false)
          : null,
      onTapCancel: () {
        if (_down) setState(() => _down = false);
      },
      onTap: widget.enabled ? widget.onTap : null,
      child: AnimatedScale(
        scale: _down ? widget.pressedScale : 1.0,
        duration: Duration(milliseconds: _down ? 85 : 180),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
