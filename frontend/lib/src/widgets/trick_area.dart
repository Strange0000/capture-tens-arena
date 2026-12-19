import 'package:flutter/material.dart';

import '../models/match_state.dart';
import '../services/audio_service.dart';
import '../theme.dart';
import 'arena_card_widget.dart';

/// Shared sizing for the trick cluster so [GameTable] always keeps a clear
/// lane around the cards with zero clipped corner pips (Round 3 / Round 8).
({double width, double height, double cardWidth}) trickAreaMetrics(
  double screenWidth, {
  double scale = 1.0,
}) {
  final bool isMobile = screenWidth < 450;
  final bool extraNarrowPhone = screenWidth < 360;
  final double width = extraNarrowPhone
      ? 142.0
      : isMobile
          ? 176.0
          : 204.0;
  final double height = extraNarrowPhone
      ? 124.0
      : isMobile
          ? 148.0
          : 178.0;
  final double cardWidth = extraNarrowPhone
      ? 38.0
      : isMobile
          ? 44.0
          : 52.0;
  return (
    width: width * scale,
    height: height * scale,
    cardWidth: cardWidth * scale,
  );
}

/// Renders the 4 cards of the current trick in a cross layout.
/// Cards fly in from each player's seat direction with tilt + shadow drop,
/// golden `10` cards gleam with a pulsing aura, and when the trick resolves
/// the winning card spotlights before the cluster sweeps toward the winner.
class TrickArea extends StatefulWidget {
  const TrickArea({
    super.key,
    required this.trick,
    required this.powerSuit,
    required this.mySeat,
    this.scale = 1.0,
  });

  final CurrentTrick trick;
  final String? powerSuit;
  final int mySeat;
  final double scale;

  @override
  State<TrickArea> createState() => _TrickAreaState();
}

class _TrickAreaState extends State<TrickArea> with TickerProviderStateMixin {
  final Set<String> _animatedKeys = {};
  final Map<int, AnimationController> _controllers = {};
  final Map<int, Animation<Offset>> _slideAnimations = {};
  final Map<int, Animation<double>> _fadeAnimations = {};
  final Map<int, Animation<double>> _scaleAnimations = {};
  final Map<int, Animation<double>> _rotateZAnimations = {};
  final Map<int, Animation<double>> _rotateYAnimations = {};

  AnimationController? _sweepCtrl;
  int? _sweepingToSeat;

  @override
  void initState() {
    super.initState();
    for (final play in widget.trick.plays) {
      _animatedKeys.add('${widget.trick.index}-${play.seat}');
    }
    if (widget.trick.winnerSeat != null) {
      _scheduleSweep(widget.trick.winnerSeat!);
    }
  }

  @override
  void didUpdateWidget(TrickArea oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.trick.index != widget.trick.index) {
      _disposeControllers();
      _animatedKeys.clear();
      _sweepCtrl?.dispose();
      _sweepCtrl = null;
      _sweepingToSeat = null;
    }

    for (final play in widget.trick.plays) {
      final key = '${widget.trick.index}-${play.seat}';
      if (!_animatedKeys.contains(key)) {
        _animatedKeys.add(key);
        _startFlyIn(play.seat);
      }
    }

    if (oldWidget.trick.winnerSeat == null && widget.trick.winnerSeat != null) {
      _scheduleSweep(widget.trick.winnerSeat!);
    }
  }

  void _scheduleSweep(int winnerSeat) {
    _sweepingToSeat = winnerSeat;
    Future.delayed(const Duration(milliseconds: 950), () {
      if (!mounted || _sweepingToSeat != winnerSeat) return;
      _sweepCtrl?.dispose();
      _sweepCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 420),
      )..forward();
      setState(() {});
    });
  }

  void _startFlyIn(int seat) {
    AudioService.instance.playCardPlace();
    AudioService.instance.hapticLight();

    _controllers[seat]?.dispose();
    final controller = AnimationController(
      duration: const Duration(milliseconds: 440),
      vsync: this,
    );

    final rel = (seat - widget.mySeat + 4) % 4;
    final beginOffset = _offsetForRelativeSeat(rel, 2.5);
    final tilt = switch (rel) {
      1 => 0.16,
      3 => -0.16,
      2 => -0.08,
      _ => 0.08,
    };

    _slideAnimations[seat] = Tween<Offset>(
      begin: beginOffset,
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: controller, curve: Curves.easeOutBack));

    _fadeAnimations[seat] = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: controller,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
      ),
    );

    _scaleAnimations[seat] = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.42, end: 0.94)
            .chain(CurveTween(curve: Curves.easeInCubic)),
        weight: 60,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.94, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 40,
      ),
    ]).animate(controller);

    _rotateZAnimations[seat] = Tween<double>(begin: tilt, end: 0.0).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeOutCubic),
    );

    _rotateYAnimations[seat] = Tween<double>(begin: 0.45, end: 0.0).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeOutCubic),
    );

    _controllers[seat] = controller;
    controller.forward();
  }

  Offset _offsetForRelativeSeat(int relativeSeat, double distance) {
    return switch (relativeSeat) {
      0 => Offset(0.0, distance),
      1 => Offset(distance, 0.0),
      2 => Offset(0.0, -distance),
      3 => Offset(-distance, 0.0),
      _ => Offset.zero,
    };
  }

  void _disposeControllers() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();
    _slideAnimations.clear();
    _fadeAnimations.clear();
    _scaleAnimations.clear();
    _rotateZAnimations.clear();
    _rotateYAnimations.clear();
  }

  @override
  void dispose() {
    _sweepCtrl?.dispose();
    _disposeControllers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Map<int, TrickPlay> byRelativeSeats = {};
    for (final play in widget.trick.plays) {
      final relativeSeat = (play.seat - widget.mySeat + 4) % 4;
      byRelativeSeats[relativeSeat] = play;
    }

    final double sw = MediaQuery.sizeOf(context).width;
    final metrics = trickAreaMetrics(sw, scale: widget.scale);
    final double width = metrics.width;
    final double height = metrics.height;
    final double cardWidth = metrics.cardWidth;

    final stackContent = SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (byRelativeSeats[2] != null)
            Align(
              alignment: const Alignment(0.0, -0.6),
              child: _buildAnimatedCard(
                byRelativeSeats[2]!.seat,
                byRelativeSeats[2]!,
                cardWidth,
              ),
            ),
          if (byRelativeSeats[1] != null)
            Align(
              alignment: const Alignment(0.75, 0.0),
              child: _buildAnimatedCard(
                byRelativeSeats[1]!.seat,
                byRelativeSeats[1]!,
                cardWidth,
              ),
            ),
          if (byRelativeSeats[3] != null)
            Align(
              alignment: const Alignment(-0.75, 0.0),
              child: _buildAnimatedCard(
                byRelativeSeats[3]!.seat,
                byRelativeSeats[3]!,
                cardWidth,
              ),
            ),
          if (byRelativeSeats[0] != null)
            Align(
              alignment: const Alignment(0.0, 0.6),
              child: _buildAnimatedCard(
                byRelativeSeats[0]!.seat,
                byRelativeSeats[0]!,
                cardWidth,
              ),
            ),
          if (widget.trick.plays.isEmpty)
            Center(
              child: Transform(
                transform: Matrix4.skewX(-0.18),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: ArenaColors.panel.withValues(alpha: 0.65),
                    border: Border.all(
                      color: ArenaColors.emerald.withValues(alpha: 0.45),
                      width: 1.1,
                    ),
                  ),
                  child: Transform(
                    transform: Matrix4.skewX(0.18),
                    child: Text(
                      'PLAY A CARD',
                      maxLines: 1,
                      softWrap: false,
                      style: ArenaText.display(
                        color: ArenaColors.emerald,
                        size: 12.5,
                        weight: FontWeight.w900,
                        letterSpacing: 0.9,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    if (_sweepCtrl == null || _sweepingToSeat == null) {
      return stackContent;
    }

    final winRel = (_sweepingToSeat! - widget.mySeat + 4) % 4;
    final sweepTarget = _offsetForRelativeSeat(winRel, 110.0);

    return AnimatedBuilder(
      animation: _sweepCtrl!,
      builder: (context, child) {
        final t = Curves.easeInCubic.transform(_sweepCtrl!.value);
        return Opacity(
          opacity: (1.0 - t).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: sweepTarget * t,
            child: Transform.scale(
              scale: 1.0 - 0.38 * t,
              child: child,
            ),
          ),
        );
      },
      child: stackContent,
    );
  }

  Widget _buildAnimatedCard(int seat, TrickPlay play, double cardWidth) {
    final isWinner = widget.trick.winnerSeat == seat;
    final card = _PlayedCard(
      play: play,
      powerSuit: widget.powerSuit,
      isWinner: isWinner,
      cardWidth: cardWidth,
    );

    if (_controllers.containsKey(seat) && _slideAnimations.containsKey(seat)) {
      final controller = _controllers[seat]!;
      return AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final rotateYValue = _rotateYAnimations[seat]?.value ?? 0.0;
          final rotateZValue = _rotateZAnimations[seat]?.value ?? 0.0;
          final fadeValue = _fadeAnimations[seat]?.value ?? 1.0;

          return SlideTransition(
            position: _slideAnimations[seat]!,
            child: FadeTransition(
              opacity: _fadeAnimations[seat]!,
              child: ScaleTransition(
                scale: _scaleAnimations[seat]!,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.002)
                    ..rotateY(rotateYValue)
                    ..rotateZ(rotateZValue),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: 0.12 + 0.28 * fadeValue),
                          blurRadius: 4.0 + 10.0 * fadeValue,
                          offset: Offset(0, 2.0 + 4.0 * fadeValue),
                        ),
                      ],
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          );
        },
        child: card,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.36),
            blurRadius: 12.0,
            offset: const Offset(0, 6.0),
          ),
        ],
      ),
      child: card,
    );
  }
}

class _PlayedCard extends StatelessWidget {
  const _PlayedCard({
    required this.play,
    required this.powerSuit,
    required this.isWinner,
    required this.cardWidth,
  });

  final TrickPlay play;
  final String? powerSuit;
  final bool isWinner;
  final double cardWidth;

  @override
  Widget build(BuildContext context) {
    final isTen = play.card.rank == '10';
    final glowColor = isWinner
        ? ArenaColors.goldHighlight
        : (isTen ? ArenaColors.gold : null);

    return AnimatedScale(
      scale: isWinner ? 1.12 : 1.0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          boxShadow: glowColor != null
              ? [
                  BoxShadow(
                    color: glowColor.withValues(alpha: isWinner ? 0.65 : 0.45),
                    blurRadius: isWinner ? 20 : 14,
                    spreadRadius: isWinner ? 3 : 1,
                  ),
                ]
              : const [],
        ),
        child: ArenaCardWidget(
          card: play.card,
          powerSuit: powerSuit,
          onPlay: null,
          dimmed: false,
          width: cardWidth,
        ),
      ),
    );
  }
}
