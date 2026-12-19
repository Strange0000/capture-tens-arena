import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// High-Energy Esports motion graphic inviting portrait mobile players to
/// rotate their phone horizontally for a wider table and all 13 cards in one
/// crisp row. Pure GPU-friendly [CustomPainter], zero heavy dependencies.
class RotateLandscapeHint extends StatefulWidget {
  const RotateLandscapeHint({
    super.key,
    required this.onDismiss,
    this.autoDismissOnLandscape = true,
  });

  final VoidCallback onDismiss;
  final bool autoDismissOnLandscape;

  @override
  State<RotateLandscapeHint> createState() => _RotateLandscapeHintState();
}

class _RotateLandscapeHintState extends State<RotateLandscapeHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (widget.autoDismissOnLandscape && size.width > size.height) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDismiss();
      });
    }

    return Material(
      color: ArenaColors.ink.withValues(alpha: 0.78),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Container(
              decoration: ShapeDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [ArenaColors.panelElevated, ArenaColors.inkSoft],
                ),
                shape: BeveledRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: ArenaColors.emerald.withValues(alpha: 0.85),
                    width: 1.8,
                  ),
                ),
                shadows: [
                  BoxShadow(
                    color: ArenaColors.emerald.withValues(alpha: 0.28),
                    blurRadius: 34,
                  ),
                  BoxShadow(
                    color: ArenaColors.gold.withValues(alpha: 0.14),
                    blurRadius: 24,
                    offset: const Offset(0, -4),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.85),
                    blurRadius: 36,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // Top razor accent slash
                  Positioned(
                    top: 0,
                    left: 16,
                    right: 16,
                    child: Container(
                      height: 2.5,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            ArenaColors.emerald,
                            ArenaColors.gold,
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Motion graphic stage: rotating phone + sweeping arc + mini arena preview
                        SizedBox(
                          width: 196,
                          height: 152,
                          child: AnimatedBuilder(
                            animation: _ctrl,
                            builder: (context, _) => CustomPaint(
                              painter: _RotatePhonePainter(progress: _ctrl.value),
                              willChange: true,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Transform(
                          transform: Matrix4.skewX(-0.2),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: ArenaColors.gold.withValues(alpha: 0.16),
                              border: Border.all(color: ArenaColors.gold.withValues(alpha: 0.8)),
                            ),
                            child: Transform(
                              transform: Matrix4.skewX(0.2),
                              child: Text(
                                'PRO VIEW RECOMMENDED',
                                style: ArenaText.ui(
                                  size: 9.5,
                                  weight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                  color: ArenaColors.goldHighlight,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ShaderMask(
                          shaderCallback: (bounds) =>
                              ArenaColors.goldGradient.createShader(bounds),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              'ROTATE HORIZONTAL',
                              textAlign: TextAlign.center,
                              style: ArenaText.display(
                                size: 30,
                                weight: FontWeight.w900,
                                letterSpacing: 1.3,
                                color: Colors.white,
                                fontStyle: FontStyle.italic,
                                height: 0.96,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Turn your phone sideways for a wider arena table and all 13 cards in one big crisp row.',
                          textAlign: TextAlign.center,
                          style: ArenaText.ui(
                            size: 12.5,
                            weight: FontWeight.w500,
                            color: ArenaColors.creamMuted,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Feature badges
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            _BenefitChip(
                              icon: Icons.aspect_ratio_rounded,
                              label: 'WIDE TABLE',
                              color: ArenaColors.emerald,
                            ),
                            SizedBox(width: 8),
                            _BenefitChip(
                              icon: Icons.style_rounded,
                              label: 'ALL 13 CARDS',
                              color: ArenaColors.goldSoft,
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        // Dismiss CTA
                        GestureDetector(
                          onTap: widget.onDismiss,
                          child: Transform(
                            transform: Matrix4.skewX(-0.16),
                            child: Container(
                              width: double.infinity,
                              height: 44,
                              decoration: BoxDecoration(
                                gradient: ArenaColors.tealGradient,
                                boxShadow: [
                                  BoxShadow(
                                    color: ArenaColors.emerald.withValues(alpha: 0.42),
                                    blurRadius: 16,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Transform(
                                transform: Matrix4.skewX(0.16),
                                child: Text(
                                  'CONTINUE PLAYING',
                                  style: ArenaText.display(
                                    size: 18,
                                    weight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                    color: ArenaColors.ink,
                                    fontStyle: FontStyle.italic,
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
        ),
      ),
    );
  }
}

class _BenefitChip extends StatelessWidget {
  const _BenefitChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: ArenaText.ui(
              size: 10,
              weight: FontWeight.w700,
              letterSpacing: 0.6,
              color: color,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _RotatePhonePainter extends CustomPainter {
  _RotatePhonePainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // 1) Timeline: 0..0.18 hold portrait, 0.18..0.56 rotate to -90°, 0.56..0.86 hold landscape, 0.86..1.0 fade/reset
    final double rotT;
    final double arenaGlow;
    final double overallAlpha;
    if (progress < 0.18) {
      rotT = 0.0;
      arenaGlow = 0.0;
      overallAlpha = (progress / 0.10).clamp(0.0, 1.0);
    } else if (progress < 0.56) {
      final u = (progress - 0.18) / 0.38;
      rotT = Curves.easeInOutCubic.transform(u);
      arenaGlow = ((u - 0.6) / 0.4).clamp(0.0, 1.0);
      overallAlpha = 1.0;
    } else if (progress < 0.86) {
      rotT = 1.0;
      arenaGlow = 1.0;
      overallAlpha = 1.0;
    } else {
      rotT = 1.0;
      arenaGlow = 1.0;
      overallAlpha = (1.0 - (progress - 0.86) / 0.14).clamp(0.0, 1.0);
    }

    // 2) Pulsing radar ring behind the device
    final pulse = (progress * 2.0) % 1.0;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = ArenaColors.emerald.withValues(alpha: (1.0 - pulse) * 0.45 * overallAlpha);
    canvas.drawCircle(center, 36 + pulse * 38, ringPaint);

    // 3) Sweeping curved rotation arrow arc (top-left guiding counter-clockwise)
    final arcRect = Rect.fromCircle(center: center, radius: 64);
    final arcProgress = ((progress - 0.10) / 0.46).clamp(0.0, 1.0);
    if (arcProgress > 0.02) {
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          colors: [ArenaColors.gold, ArenaColors.emerald],
        ).createShader(arcRect);
      final sweep = -math.pi * 0.46 * Curves.easeOutCubic.transform(arcProgress);
      canvas.drawArc(arcRect, -math.pi * 0.12, sweep, false, arcPaint);

      // Arrow head at tip of arc
      final tipAngle = -math.pi * 0.12 + sweep;
      final tip = Offset(
        center.dx + math.cos(tipAngle) * 64,
        center.dy + math.sin(tipAngle) * 64,
      );
      canvas.save();
      canvas.translate(tip.dx, tip.dy);
      canvas.rotate(tipAngle - math.pi / 2);
      final head = Path()
        ..moveTo(0, -6)
        ..lineTo(-5.5, 5)
        ..lineTo(5.5, 5)
        ..close();
      canvas.drawPath(
        head,
        Paint()..color = ArenaColors.emerald.withValues(alpha: overallAlpha),
      );
      canvas.restore();
    }

    // 4) Faint ghost outline showing the target landscape shape
    final ghostPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = ArenaColors.emerald.withValues(alpha: 0.24 * overallAlpha);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: 102, height: 58),
        const Radius.circular(10),
      ),
      ghostPaint,
    );

    // 5) Rotating animated phone frame
    final angle = -math.pi / 2 * rotT;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    final phoneRect = Rect.fromCenter(center: Offset.zero, width: 58, height: 102);
    final phoneRRect = RRect.fromRectAndRadius(phoneRect, const Radius.circular(10));

    // Soft glow behind phone
    canvas.drawRRect(
      phoneRRect,
      Paint()
        ..color = Color.lerp(ArenaColors.gold, ArenaColors.emerald, rotT)!
            .withValues(alpha: 0.22 * overallAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // Body fill
    canvas.drawRRect(
      phoneRRect,
      Paint()..color = ArenaColors.panel.withValues(alpha: 0.96 * overallAlpha),
    );

    // Screen area
    final screenRect = Rect.fromCenter(center: Offset.zero, width: 48, height: 84);
    canvas.drawRRect(
      RRect.fromRectAndRadius(screenRect, const Radius.circular(5)),
      Paint()..color = ArenaColors.ink.withValues(alpha: overallAlpha),
    );

    // Mini table + cards lighting up inside the screen once horizontal
    if (arenaGlow > 0.05) {
      final ovalPaint = Paint()
        ..color = ArenaColors.feltLight.withValues(alpha: 0.9 * arenaGlow * overallAlpha);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(-4, 0), width: 32, height: 58),
        ovalPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(-4, 0), width: 32, height: 58),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = ArenaColors.gold.withValues(alpha: 0.8 * arenaGlow * overallAlpha),
      );
      // Tiny glowing hand strip on the bottom edge of the rotated phone (+X in local coords)
      final cardPaint = Paint()
        ..color = ArenaColors.goldHighlight.withValues(alpha: 0.92 * arenaGlow * overallAlpha);
      for (var i = 0; i < 5; i++) {
        final cy = -24.0 + i * 12.0;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(17, cy), width: 10, height: 7),
            const Radius.circular(1.5),
          ),
          cardPaint,
        );
      }
    }

    // Crisp rim border
    canvas.drawRRect(
      phoneRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = Color.lerp(ArenaColors.goldSoft, ArenaColors.emerald, rotT)!
            .withValues(alpha: overallAlpha),
    );

    // Notch pill
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-7, -47, 14, 2.6),
        const Radius.circular(2),
      ),
      Paint()..color = ArenaColors.creamMuted.withValues(alpha: 0.65 * overallAlpha),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_RotatePhonePainter old) => old.progress != progress;
}
