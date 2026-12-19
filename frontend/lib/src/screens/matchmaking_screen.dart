import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/ambient_motion.dart';
import '../widgets/royal_widgets.dart';

class MatchmakingScreen extends StatefulWidget {
  const MatchmakingScreen({super.key});

  @override
  State<MatchmakingScreen> createState() => _MatchmakingScreenState();
}

class _MatchmakingScreenState extends State<MatchmakingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  late final AnimationController _rotateCtrl;
  late final AnimationController _searchCtrl;
  int _elapsedSeconds = 0;
  bool _navigationTriggered = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _rotateCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
    _searchCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();

    _startTimer();
  }

  void _startTimer() {
    Future.delayed(const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() => _elapsedSeconds++);
      _startTimer();
    });
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _rotateCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  String get _elapsed {
    final m = _elapsedSeconds ~/ 60;
    final s = _elapsedSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final isCustom = app.roomCode != null || app.match?.mode == 'private';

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

    if (!_navigationTriggered && app.match != null) {
      _navigationTriggered = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          Navigator.pushReplacementNamed(context, '/game');
        }
      });
    } else if (!_navigationTriggered &&
        app.lobbyStatus == LobbyStatus.idle &&
        app.match == null) {
      if (ModalRoute.of(context)?.isCurrent == true && !_leaving) {
        _navigationTriggered = true;
        _leaving = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) Navigator.of(context).pop();
        });
      }
    }

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _leaving = true;
        if (didPop &&
            app.match == null &&
            app.lobbyStatus == LobbyStatus.queuing) {
          app.cancelRankedQueue();
        }
      },
      child: Scaffold(
        backgroundColor: ArenaColors.ink,
        body: RoyalBackground(
          backdropAsset: ArenaAssets.lobbyBackdrop,
          showDiagonalSplit: true,
          motionIntensity: 1.05,
          showLightRays: true,
          child: Stack(
            children: [
              const Positioned.fill(
                child: KineticWatermarkTen(
                  text: '2V2',
                  alignment: Alignment(-0.98, 0.25),
                  fontSize: 360,
                  angle: -0.14,
                  color: ArenaColors.gold,
                  opacity: 0.055,
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isShort = constraints.maxHeight < 560;
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: constraints.maxHeight),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  // Tactical sweeping radar core
                                  _AnimatedPortal(
                                    pulseCtrl: _pulseCtrl,
                                    rotateCtrl: _rotateCtrl,
                                    searchCtrl: _searchCtrl,
                                    size: isShort ? 136 : 210,
                                  ),

                                  SizedBox(height: isShort ? 20 : 34),

                                  // Live status tag
                                  Transform(
                                    transform: Matrix4.skewX(-0.2),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: ArenaColors.gold.withValues(alpha: 0.14),
                                        border: Border.all(
                                          color: ArenaColors.gold,
                                          width: 1.2,
                                        ),
                                      ),
                                      child: Transform(
                                        transform: Matrix4.skewX(0.2),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 7,
                                              height: 7,
                                              color: ArenaColors.gold,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              isCustom
                                                  ? 'CUSTOM SALON'
                                                  : 'FINDING OPPONENTS',
                                              style: ArenaText.ui(
                                                size: 10.5,
                                                letterSpacing: 1.8,
                                                weight: FontWeight.w800,
                                                color: ArenaColors.goldHighlight,
                                                height: 1.0,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),

                                  ShaderMask(
                                    shaderCallback: (bounds) =>
                                        ArenaColors.goldGradient.createShader(bounds),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      child: Text(
                                        (isCustom
                                                ? 'ROOM ${app.roomCode ?? ""}'
                                                : 'RANKED ARENA')
                                            .toUpperCase(),
                                        textAlign: TextAlign.center,
                                        style: ArenaText.display(
                                          size: 40,
                                          weight: FontWeight.w900,
                                          letterSpacing: 1.6,
                                          color: Colors.white,
                                          fontStyle: FontStyle.italic,
                                          height: 0.96,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    isCustom
                                        ? 'Waiting for squadmates to enter salon…'
                                        : (_elapsedSeconds < 4
                                            ? 'Scanning for players near your MMR…'
                                            : (_elapsedSeconds < 8
                                                ? 'Balancing competitive 2v2 squads…'
                                                : 'Preparing the Arena table…')),
                                    textAlign: TextAlign.center,
                                    style: ArenaText.ui(
                                      color: ArenaColors.creamMuted,
                                      size: 13.5,
                                      weight: FontWeight.w500,
                                    ),
                                  ),

                                  SizedBox(height: isShort ? 14 : 26),

                                  // Skewed glowing timer readout
                                  Transform(
                                    transform: Matrix4.skewX(-0.18),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 26, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: ArenaColors.panel.withValues(alpha: 0.92),
                                        border: Border.all(
                                          color: ArenaColors.emerald,
                                          width: 1.4,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: ArenaColors.emerald.withValues(alpha: 0.25),
                                            blurRadius: 18,
                                          ),
                                        ],
                                      ),
                                      child: Transform(
                                        transform: Matrix4.skewX(0.18),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.timer_outlined,
                                              color: ArenaColors.emerald,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 9),
                                            Text(
                                              _elapsed,
                                              style: ArenaText.display(
                                                size: 28,
                                                weight: FontWeight.w900,
                                                color: ArenaColors.emerald,
                                                letterSpacing: 1.8,
                                                fontStyle: FontStyle.italic,
                                                height: 1.0,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  if (!isCustom && app.rankInfo != null) ...[
                                    const SizedBox(height: 14),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 7),
                                      decoration: ShapeDecoration(
                                        color: app.rankInfo!.color.withValues(alpha: 0.12),
                                        shape: BeveledRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                          side: BorderSide(
                                            color: app.rankInfo!.color.withValues(alpha: 0.65),
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Image.asset(
                                            app.rankInfo!.icon,
                                            height: 20,
                                            width: 20,
                                            errorBuilder: (_, __, ___) => Icon(
                                              Icons.military_tech_rounded,
                                              size: 18,
                                              color: app.rankInfo!.color,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${app.rankInfo!.displayName.toUpperCase()}  ·  ${app.rankInfo!.mmr} MMR',
                                            style: ArenaText.ui(
                                              color: app.rankInfo!.color,
                                              weight: FontWeight.w800,
                                              size: 12,
                                              tabular: true,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],

                                  SizedBox(height: isShort ? 14 : 24),
                                  const _DotLoader(),
                                  SizedBox(height: isShort ? 20 : 32),

                                  // Cancel Search trigger
                                  SizedBox(
                                    width: 240,
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(
                                          color: ArenaColors.ruby,
                                          width: 1.4,
                                        ),
                                        backgroundColor:
                                            ArenaColors.ruby.withValues(alpha: 0.10),
                                        foregroundColor: ArenaColors.ruby,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 24, vertical: 14),
                                        shape: BeveledRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                      ),
                                      onPressed: () => app.cancelRankedQueue(),
                                      icon: const Icon(Icons.close_rounded, size: 18),
                                      label: Text(
                                        'CANCEL SEARCH',
                                        style: ArenaText.display(
                                          size: 17,
                                          weight: FontWeight.w900,
                                          letterSpacing: 1.2,
                                          color: ArenaColors.ruby,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedPortal extends StatelessWidget {
  const _AnimatedPortal({
    required this.pulseCtrl,
    required this.rotateCtrl,
    required this.searchCtrl,
    this.size = 210,
  });

  final AnimationController pulseCtrl;
  final AnimationController rotateCtrl;
  final AnimationController searchCtrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final f = size / 210;
    return SizedBox(
      width: size,
      height: size,
      child: AnimatedBuilder(
        animation: Listenable.merge([pulseCtrl, rotateCtrl, searchCtrl]),
        builder: (context, _) {
          final pulse = Curves.easeInOut.transform(pulseCtrl.value);
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ArenaColors.gold.withValues(alpha: 0.18 + pulse * 0.22),
                    width: 1.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: ArenaColors.gold.withValues(alpha: 0.08 + pulse * 0.14),
                      blurRadius: 30 + pulse * 18,
                      spreadRadius: pulse * 6,
                    ),
                  ],
                ),
              ),
              Container(
                width: 152 * f,
                height: 152 * f,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ArenaColors.emerald.withValues(alpha: 0.28 + pulse * 0.28),
                    width: 1.6,
                  ),
                ),
              ),
              Transform.rotate(
                angle: rotateCtrl.value * 2 * pi,
                child: CustomPaint(
                  size: Size(140 * f, 140 * f),
                  painter: _ArcPainter(),
                ),
              ),
              Container(
                width: 78 * f,
                height: 78 * f,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      ArenaColors.emerald.withValues(alpha: 0.36 + pulse * 0.2),
                      ArenaColors.emerald.withValues(alpha: 0.06),
                      Colors.transparent,
                    ],
                  ),
                  border: Border.all(
                    color: ArenaColors.emerald,
                    width: 2.0,
                  ),
                ),
                child: Icon(
                  Icons.radar_rounded,
                  color: ArenaColors.emerald,
                  size: 34 * f,
                ),
              ),
              Transform.rotate(
                angle: searchCtrl.value * 2 * pi,
                child: Container(
                  width: 2.0,
                  height: 78 * f,
                  margin: EdgeInsets.only(bottom: 78 * f),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        ArenaColors.goldHighlight,
                        ArenaColors.emerald.withValues(alpha: 0.4),
                        Colors.transparent,
                      ],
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

class _ArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: size.width / 2,
    );
    canvas.drawArc(
      rect,
      0,
      pi * 0.72,
      false,
      Paint()
        ..color = ArenaColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      rect,
      pi,
      pi * 0.42,
      false,
      Paint()
        ..color = ArenaColors.emerald
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DotLoader extends StatefulWidget {
  const _DotLoader();

  @override
  State<_DotLoader> createState() => _DotLoaderState();
}

class _DotLoaderState extends State<_DotLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  int _activeDot = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          setState(() => _activeDot = (_activeDot + 1) % 3);
          _ctrl.reset();
          _ctrl.forward();
        }
      });
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        final active = i == _activeDot;
        return Transform(
          transform: Matrix4.skewX(-0.28),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            width: active ? 28 : 10,
            height: 6,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            color: active
                ? ArenaColors.gold
                : ArenaColors.cream.withValues(alpha: 0.16),
          ),
        );
      }),
    );
  }
}
