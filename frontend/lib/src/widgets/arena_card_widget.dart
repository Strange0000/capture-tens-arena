import 'dart:math';
import 'package:flutter/material.dart';

import '../models/arena_card.dart';
import '../services/audio_service.dart';
import '../theme.dart';
import 'arena_fx.dart';

/// Velvet Crown playing card: warm ivory linen stock, crisp ruby &
/// obsidian pips, collector gold-foil gleam on `10`s, subtle emerald-gold
/// trump badge on Power Suit cards, and real emerald-gold filigree backs.
///
/// Tap reliability invariant (Round 12, verified by swallowed_tap_test.dart):
/// raw [Listener] tracks pointer down/move/up with `_kTapSlop = 12.0` and
/// sits INSIDE the hover-raise [AnimatedContainer] so the hit box follows
/// the raised card and never loses a tap to gesture-arena contention.
class ArenaCardWidget extends StatefulWidget {
  const ArenaCardWidget({
    super.key,
    required this.card,
    required this.powerSuit,
    required this.onPlay,
    this.onIllegalTap,
    this.dimmed = false,
    this.isLegal = true,
    this.small = false,
    this.faceDown = false,
    this.width,
    this.customSuitColor,
  });

  final ArenaCard card;
  final String? powerSuit;
  final VoidCallback? onPlay;
  final VoidCallback? onIllegalTap;
  final bool dimmed;
  final bool isLegal;
  final bool small;
  final bool faceDown;
  final double? width;
  final Color? customSuitColor;

  @override
  State<ArenaCardWidget> createState() => _ArenaCardWidgetState();
}

class _ArenaCardWidgetState extends State<ArenaCardWidget> {
  bool _pressed = false;
  bool _hovered = false;

  static const _kTapSlop = 12.0;
  int? _downPointer;
  Offset? _downPosition;

  bool get _tappable => widget.onPlay != null || widget.onIllegalTap != null;

  void _onPointerDown(PointerDownEvent event) {
    if (_downPointer != null || !_tappable) return;
    _downPointer = event.pointer;
    _downPosition = event.position;
    setState(() => _pressed = true);
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _downPointer) return;
    if (_downPosition != null &&
        (event.position - _downPosition!).distance > _kTapSlop) {
      if (_pressed) setState(() => _pressed = false);
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    if (event.pointer != _downPointer) return;
    final downPosition = _downPosition;
    _downPointer = null;
    _downPosition = null;
    if (_pressed) setState(() => _pressed = false);
    if (downPosition == null) return;
    if ((event.position - downPosition).distance <= _kTapSlop) _fireTap();
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _downPointer) return;
    _downPointer = null;
    _downPosition = null;
    if (_pressed) setState(() => _pressed = false);
  }

  void _fireTap() {
    if (!mounted) return;
    final isPlayable =
        widget.onPlay != null && widget.isLegal && !widget.dimmed;
    if (isPlayable) {
      widget.onPlay?.call();
    } else {
      widget.onIllegalTap?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final double w = widget.width ?? (widget.small ? 50.0 : 70.0);
    final double h = w * 1.428;
    final double scale = w / 70.0;

    if (widget.faceDown) return _CardBack(width: w, height: h);

    final isPower = widget.card.suit == widget.powerSuit;
    final isTen = widget.card.rank == '10';
    final isRed = widget.card.suit == 'hearts' || widget.card.suit == 'diamonds';
    final suitColor = widget.customSuitColor ??
        (isRed ? ArenaColors.pipRed : ArenaColors.pipBlack);

    final isPlayable = widget.onPlay != null && widget.isLegal && !widget.dimmed;
    final effectivelyDimmed = widget.dimmed || !widget.isLegal;
    final isHovered = _hovered && isPlayable;

    final Border border = isTen
        ? Border.all(
            color: ArenaColors.goldHighlight,
            width: isPlayable ? 2.4 : 1.7,
          )
        : isPower
            ? Border.all(
                color: ArenaColors.emerald,
                width: isPlayable ? 2.1 : 1.5,
              )
            : Border.all(
                color: isPlayable
                    ? ArenaColors.goldSoft.withValues(alpha: 0.88)
                    : const Color(0xFFCBBFA5),
                width: isPlayable ? 1.6 : 0.9,
              );

    final faceContent = ClipRRect(
      borderRadius: BorderRadius.circular(9.5 * scale),
      child: Stack(
        children: [
          // Warm ivory linen sheen + subtle bottom vignette
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isTen
                      ? const [
                          Color(0xFFFFFCF0),
                          Color(0xFFFDF3D6),
                          Color(0xFFF2E0B2),
                        ]
                      : const [
                          ArenaColors.cardWhite,
                          Color(0xFFF9F3E5),
                          ArenaColors.cardShade,
                        ],
                ),
              ),
            ),
          ),

          // Collector inner double frame on 10s
          if (isTen)
            Positioned.fill(
              child: Container(
                margin: EdgeInsets.all(2.8 * scale),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6.5 * scale),
                  border: Border.all(
                    color: ArenaColors.goldDeep.withValues(alpha: 0.45),
                    width: 0.9 * scale,
                  ),
                ),
              ),
            ),

          // Top-left corner pip (rank + suit) — oversized for crisp mobile legibility
          Positioned(
            top: 3.5 * scale,
            left: 4.5 * scale,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.card.rank,
                  style: ArenaText.ui(
                    color: suitColor,
                    size: 19.5 * scale,
                    weight: FontWeight.w800,
                    height: 0.98,
                    letterSpacing: isTen ? -1.0 : -0.2,
                    tabular: true,
                  ),
                ),
                Text(
                  _suitSymbol(widget.card.suit),
                  style: TextStyle(
                    color: suitColor,
                    fontSize: 13.5 * scale,
                    height: 1.0,
                  ),
                ),
              ],
            ),
          ),

          // Center emblem — ornate 10 medallion for Tens, crisp suit pip otherwise
          Center(
            child: isTen
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _suitSymbol(widget.card.suit),
                        style: TextStyle(
                          color: suitColor,
                          fontSize: 24 * scale,
                          height: 1.0,
                        ),
                      ),
                      if (scale >= 0.52)
                        Container(
                          margin: EdgeInsets.only(top: 1.5 * scale),
                          padding: EdgeInsets.symmetric(
                            horizontal: 5 * scale,
                            vertical: 1 * scale,
                          ),
                          decoration: BoxDecoration(
                            color: ArenaColors.gold.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(6 * scale),
                            border: Border.all(
                              color: ArenaColors.goldDeep.withValues(alpha: 0.6),
                              width: 0.6,
                            ),
                          ),
                          child: Text(
                            '★ 10',
                            style: ArenaText.ui(
                              size: 7.5 * scale,
                              weight: FontWeight.w800,
                              color: ArenaColors.goldDark,
                              height: 1.0,
                            ),
                          ),
                        ),
                    ],
                  )
                : Text(
                    _suitSymbol(widget.card.suit),
                    style: TextStyle(
                      color: suitColor.withValues(alpha: 0.94),
                      fontSize: 32 * scale,
                      fontWeight: FontWeight.bold,
                      height: 1.0,
                    ),
                  ),
          ),

          // Bottom-right corner pip (rotated 180°) — oversized for crisp mobile legibility
          Positioned(
            bottom: 3.5 * scale,
            right: 4.5 * scale,
            child: Transform.rotate(
              angle: pi,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.card.rank,
                    style: ArenaText.ui(
                      color: suitColor,
                      size: 19.5 * scale,
                      weight: FontWeight.w800,
                      height: 0.98,
                      letterSpacing: isTen ? -1.0 : -0.2,
                      tabular: true,
                    ),
                  ),
                  Text(
                    _suitSymbol(widget.card.suit),
                    style: TextStyle(
                      color: suitColor,
                      fontSize: 13.5 * scale,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Power Suit (Trump) crown-gold badge in top-right corner
          if (isPower)
            Positioned(
              top: 3 * scale,
              right: 3 * scale,
              child: Container(
                width: 11 * scale,
                height: 11 * scale,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [ArenaColors.goldHighlight, ArenaColors.goldDeep],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: ArenaColors.gold.withValues(alpha: 0.6),
                      blurRadius: 5,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  '★',
                  style: TextStyle(
                    fontSize: 7 * scale,
                    color: ArenaColors.ink,
                    height: 1.0,
                  ),
                ),
              ),
            ),

          // Diagonal satin gloss
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.22),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.04),
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Opacity(
      opacity: effectivelyDimmed ? 0.38 : 1.0,
      child: MouseRegion(
        onEnter: isPlayable
            ? (_) {
                AudioService.instance.playCardClick();
                setState(() => _hovered = true);
              }
            : null,
        onExit: (_) => setState(() => _hovered = false),
        cursor: isPlayable
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 190),
          curve: Curves.easeOutCubic,
          transform: isHovered
              ? (Matrix4.identity()
                ..setEntry(3, 2, 0.003)
                ..translate(0.0, -15.0, 34.0))
              : (isPlayable && !widget.small
                  ? (Matrix4.identity()..translate(0.0, -5.0, 0.0))
                  : Matrix4.identity()),
          transformAlignment: Alignment.center,
          child: Semantics(
            button: true,
            label: '${widget.card.rank} of ${widget.card.suit}',
            onTap: _fireTap,
            child: Listener(
              onPointerDown: _onPointerDown,
              onPointerMove: _onPointerMove,
              onPointerUp: _onPointerUp,
              onPointerCancel: _onPointerCancel,
              child: AnimatedScale(
                scale: _pressed ? 0.92 : 1.0,
                duration: Duration(milliseconds: _pressed ? 75 : 160),
                curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  width: w,
                  height: h,
                  margin: EdgeInsets.symmetric(horizontal: 3 * scale),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10 * scale),
                    color: ArenaColors.cardWhite,
                    border: border,
                    boxShadow: [
                      // Thick physical linen card edge
                      BoxShadow(
                        color: isTen
                            ? ArenaColors.goldDeep
                            : const Color(0xFFD2C7B0),
                        offset: Offset(0, 2.6 * scale),
                        blurRadius: 0,
                      ),
                      if (isPlayable)
                        BoxShadow(
                          color: (isTen
                                  ? ArenaColors.gold
                                  : (isPower
                                      ? ArenaColors.emerald
                                      : ArenaColors.goldSoft))
                              .withValues(
                            alpha: isHovered
                                ? 0.72
                                : (isTen ? 0.48 : (isPower ? 0.40 : 0.24)),
                          ),
                          blurRadius: isHovered ? 22 : (isTen ? 14 : 10),
                          spreadRadius: isHovered ? 2.5 : (isTen ? 1 : 0.3),
                        ),
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isHovered ? 0.48 : 0.26,
                        ),
                        blurRadius: isHovered ? 20 : 8,
                        offset: Offset(0, isHovered ? 12 : 3),
                      ),
                    ],
                  ),
                  child: (isTen && isPlayable && !widget.small)
                      ? ArenaShimmer(
                          borderRadius: 9.5 * scale,
                          intensity: 0.34,
                          period: const Duration(milliseconds: 2800),
                          child: faceContent,
                        )
                      : faceContent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Velvet Crown card back using the bespoke emerald-gold filigree illustration.
class _CardBack extends StatelessWidget {
  const _CardBack({required this.width, required this.height});
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: ArenaColors.gold.withValues(alpha: 0.55),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.42),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        ArenaAssets.cardBack,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                ArenaColors.feltLight,
                ArenaColors.felt,
                ArenaColors.feltDark,
              ],
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '✦',
            style: TextStyle(
              color: ArenaColors.gold.withValues(alpha: 0.6),
              fontSize: width * 0.25,
            ),
          ),
        ),
      ),
    );
  }
}

String suitSymbol(String suit) {
  return _suitSymbol(suit);
}

String _suitSymbol(String suit) {
  return switch (suit) {
    'hearts' => '♥',
    'diamonds' => '♦',
    'clubs' => '♣',
    'spades' => '♠',
    _ => '?',
  };
}

Widget suitImage(String suit, double size) {
  return Image.asset(
    'assets/images/suit_$suit.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
  );
}
