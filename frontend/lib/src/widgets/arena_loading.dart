import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'ambient_motion.dart';
import 'royal_widgets.dart';

/// High-energy esports match loader: diagonal amber/teal volumetric slashes,
/// massive bleeding `10` watermark, orbiting suit cards around the shield
/// emblem, skewed molten energy progress rail, and rotating status cues.
class ArenaLoading extends StatefulWidget {
  const ArenaLoading({
    super.key,
    required this.message,
    this.subMessage,
    this.showLogo = true,
  });

  final String message;
  final String? subMessage;
  final bool showLogo;

  @override
  State<ArenaLoading> createState() => _ArenaLoadingState();
}

class _ArenaLoadingState extends State<ArenaLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  Timer? _tipTimer;
  int _tipIndex = 0;

  static const List<String> _atmosphereCues = [
    'Shuffling the 52-card competitive deck…',
    'Syncing arena servers & matchmaking…',
    'Locking the four golden tens into play…',
    'Calibrating 2v2 squad seating…',
    'Powering up the arena spotlights…',
  ];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    _tipTimer = Timer.periodic(const Duration(milliseconds: 2400), (_) {
      if (mounted) {
        setState(() {
          _tipIndex = (_tipIndex + 1) % _atmosphereCues.length;
        });
      }
    });
  }

  @override
  void dispose() {
    _tipTimer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveSubMessage =
        widget.subMessage != null && widget.subMessage!.isNotEmpty
            ? widget.subMessage!
            : _atmosphereCues[_tipIndex];

    return Scaffold(
      backgroundColor: ArenaColors.ink,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 520;
          final crestSize = isMobile ? 96.0 : 116.0;
          final orbitRx = isMobile ? 108.0 : 144.0;

          return Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  ArenaAssets.loadingBackdrop,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: ArenaColors.ink),
                ),
              ),
              const Positioned.fill(
                child: AmbientSalonMotion(
                  showLightRays: true,
                  showDiagonalSplit: true,
                  showDust: true,
                  showGrid: true,
                  intensity: 1.2,
                  particleCount: 34,
                ),
              ),
              KineticWatermarkTen(
                alignment: Alignment.center,
                fontSize: isMobile ? 280 : 420,
                opacity: 0.06,
              ),
              Center(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.showLogo) ...[
                        SizedBox(
                          width: orbitRx * 2 + 64,
                          height: isMobile ? 180 : 216,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              _TacticalSpinRings(
                                outerSize: isMobile ? 154 : 186,
                                innerSize: isMobile ? 124 : 148,
                              ),
                              OrbitingCardsRing(
                                radiusX: orbitRx,
                                radiusY: isMobile ? 42 : 52,
                                cardCount: 4,
                                cardWidth: isMobile ? 24 : 28,
                                period: const Duration(seconds: 6),
                              ),
                              VelvetCrest(
                                size: crestSize,
                                borderRadius: 18,
                                pulse: _pulseCtrl,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        RoyalTitle(
                          'Capture Tens Arena',
                          fontSize: isMobile ? 32 : 42,
                          letterSpacing: 1.8,
                        ),
                        const SizedBox(height: 22),
                      ] else ...[
                        const _TacticalSpinRings(outerSize: 72, innerSize: 48),
                        const SizedBox(height: 22),
                      ],

                      // Skewed status badge
                      Transform(
                        transform: Matrix4.skewX(-0.16),
                        alignment: Alignment.center,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: ArenaColors.panelElevated
                                .withValues(alpha: 0.94),
                            border: Border.all(
                              color: ArenaColors.emerald.withValues(alpha: 0.72),
                              width: 1.3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    ArenaColors.emerald.withValues(alpha: 0.25),
                                blurRadius: 18,
                              ),
                            ],
                          ),
                          child: Transform(
                            transform: Matrix4.skewX(0.16),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedBuilder(
                                  animation: _pulseCtrl,
                                  builder: (_, __) => Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: ArenaColors.emerald,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: ArenaColors.emerald,
                                          blurRadius: 6 + 8 * _pulseCtrl.value,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    widget.message.toUpperCase(),
                                    textAlign: TextAlign.center,
                                    style: ArenaText.ui(
                                      color: ArenaColors.cream,
                                      size: 12.5,
                                      weight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      ShimmerProgressBar(width: isMobile ? 210 : 280, height: 6),
                      const SizedBox(height: 14),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: Text(
                          effectiveSubMessage,
                          key: ValueKey(effectiveSubMessage),
                          textAlign: TextAlign.center,
                          style: ArenaText.ui(
                            color: ArenaColors.creamMuted,
                            size: 12.5,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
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

class _TacticalSpinRings extends StatefulWidget {
  const _TacticalSpinRings({
    required this.outerSize,
    required this.innerSize,
  });

  final double outerSize;
  final double innerSize;

  @override
  State<_TacticalSpinRings> createState() => _TacticalSpinRingsState();
}

class _TacticalSpinRingsState extends State<_TacticalSpinRings>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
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
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final v = _ctrl.value * 2 * math.pi;
          return SizedBox(
            width: widget.outerSize,
            height: widget.outerSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.rotate(
                  angle: v,
                  child: Container(
                    width: widget.outerSize,
                    height: widget.outerSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ArenaColors.gold.withValues(alpha: 0.4),
                        width: 1.8,
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        width: 9,
                        height: 9,
                        color: ArenaColors.goldHighlight,
                      ),
                    ),
                  ),
                ),
                Transform.rotate(
                  angle: -v * 1.6,
                  child: Container(
                    width: widget.innerSize,
                    height: widget.innerSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ArenaColors.emerald.withValues(alpha: 0.45),
                        width: 1.4,
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: 7,
                        height: 7,
                        color: ArenaColors.emerald,
                      ),
                    ),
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
