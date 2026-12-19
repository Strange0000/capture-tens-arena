import 'dart:ui';

import 'package:flutter/material.dart';

import '../services/audio_service.dart';
import '../theme.dart';

/// Velvet Crown Power Suit (Trump) selector plaque.
/// Compact enough for short viewports (fits inside 144px height budget).
class PowerSuitPicker extends StatefulWidget {
  const PowerSuitPicker({super.key, required this.onSelect});
  final void Function(String suit) onSelect;

  @override
  State<PowerSuitPicker> createState() => _PowerSuitPickerState();
}

class _PowerSuitPickerState extends State<PowerSuitPicker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true);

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
        final p = Curves.easeInOut.transform(_ctrl.value);
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: ArenaColors.gold.withValues(alpha: 0.14 + p * 0.14),
                blurRadius: 24 + p * 12,
                spreadRadius: 1.5,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      ArenaColors.panelElevated.withValues(alpha: 0.94),
                      ArenaColors.panel.withValues(alpha: 0.94),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: ArenaColors.gold.withValues(alpha: 0.36 + p * 0.30),
                    width: 1.3,
                  ),
                ),
                child: child,
              ),
            ),
          ),
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.workspace_premium_rounded,
                size: 16,
                color: ArenaColors.goldSoft,
              ),
              const SizedBox(width: 6),
              Text(
                'Choose your Trump suit',
                style: ArenaText.display(
                  size: 12.5,
                  color: ArenaColors.goldSoft,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _SuitButton(suit: 'spades', onSelect: widget.onSelect)),
              const SizedBox(width: 8),
              Expanded(child: _SuitButton(suit: 'hearts', onSelect: widget.onSelect)),
              const SizedBox(width: 8),
              Expanded(child: _SuitButton(suit: 'diamonds', onSelect: widget.onSelect)),
              const SizedBox(width: 8),
              Expanded(child: _SuitButton(suit: 'clubs', onSelect: widget.onSelect)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SuitButton extends StatefulWidget {
  const _SuitButton({required this.suit, required this.onSelect});
  final String suit;
  final void Function(String) onSelect;

  @override
  State<_SuitButton> createState() => _SuitButtonState();
}

class _SuitButtonState extends State<_SuitButton> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isRed = widget.suit == 'hearts' || widget.suit == 'diamonds';
    final color = isRed ? const Color(0xFFFF6878) : ArenaColors.cream;
    final name = widget.suit[0].toUpperCase() + widget.suit.substring(1);
    final active = _pressed || _hovered;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: () {
          AudioService.instance.playPowerSuit();
          AudioService.instance.hapticMedium();
          widget.onSelect(widget.suit);
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.94 : (_hovered ? 1.04 : 1.0),
          duration: Duration(milliseconds: _pressed ? 70 : 160),
          curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: active
                    ? [
                        color.withValues(alpha: 0.24),
                        ArenaColors.feltDark.withValues(alpha: 0.95),
                      ]
                    : [
                        ArenaColors.panelLight,
                        ArenaColors.inkSoft,
                      ],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: active
                    ? ArenaColors.gold
                    : ArenaColors.gold.withValues(alpha: 0.22),
                width: active ? 1.6 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: ArenaColors.ink,
                  offset: Offset(0, _pressed ? 0.5 : 2.5),
                  blurRadius: 0,
                ),
                if (active)
                  BoxShadow(
                    color: color.withValues(alpha: 0.34),
                    blurRadius: 16,
                    spreadRadius: 1,
                  ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _suitSymbol(widget.suit),
                  style: TextStyle(
                    fontSize: 30,
                    color: color,
                    height: 1.0,
                    shadows: [
                      Shadow(
                        color: color.withValues(alpha: active ? 0.75 : 0.3),
                        blurRadius: active ? 14 : 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  name,
                  style: ArenaText.ui(
                    size: 11,
                    color: active ? ArenaColors.goldHighlight : ArenaColors.creamMuted,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _suitSymbol(String suit) {
  return switch (suit.toLowerCase()) {
    'hearts' => '♥',
    'diamonds' => '♦',
    'clubs' => '♣',
    'spades' => '♠',
    _ => '?',
  };
}
