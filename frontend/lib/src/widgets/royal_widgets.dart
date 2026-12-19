import 'package:flutter/material.dart';

import '../theme.dart';
import 'ambient_motion.dart';
import 'arena_fx.dart';

/// Shared High-Energy Esports Card Arena primitives:
/// sharp chamfered/beveled panels, angled slash buttons, condensed italic
/// headlines, diagonal split-screen backdrops, and kinetic watermarks.

class RoyalBackground extends StatelessWidget {
  const RoyalBackground({
    super.key,
    required this.child,
    this.showSuits = true,
    this.useCinematicBackdrop = true,
    this.backdropAsset,
    this.ambientMotion = true,
    this.motionIntensity = 0.85,
    this.showLightRays = true,
    this.showDiagonalSplit = false,
    this.mouseParallax = Offset.zero,
  });

  final Widget child;
  final bool showSuits;
  final bool useCinematicBackdrop;
  final String? backdropAsset;
  final bool ambientMotion;
  final double motionIntensity;
  final bool showLightRays;
  final bool showDiagonalSplit;
  final Offset mouseParallax;

  @override
  Widget build(BuildContext context) {
    final asset = backdropAsset ?? ArenaAssets.loadingBackdrop;

    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: ArenaColors.ink)),
        if (useCinematicBackdrop)
          Positioned.fill(
            child: Image.asset(
              asset,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        // Subtle vignette to keep UI punchy and legible over the art
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.05),
                radius: 1.18,
                colors: [
                  ArenaColors.ink.withValues(alpha: 0.12),
                  ArenaColors.ink.withValues(alpha: 0.45),
                  ArenaColors.ink.withValues(alpha: 0.82),
                ],
                stops: const [0.0, 0.62, 1.0],
              ),
            ),
          ),
        ),
        if (ambientMotion)
          Positioned.fill(
            child: AmbientSalonMotion(
              intensity: motionIntensity,
              showLightRays: showLightRays,
              showDiagonalSplit: showDiagonalSplit,
              showGrid: true,
              particleCount: showLightRays ? 24 : 14,
              mouseParallax: mouseParallax,
            ),
          ),
        Positioned.fill(child: child),
      ],
    );
  }
}

/// Sharp angled crest badge showcasing the blazing amber Ranked shield art.
class VelvetCrest extends StatelessWidget {
  const VelvetCrest({
    super.key,
    this.size = 96,
    this.borderRadius = 12,
    this.pulse,
  });

  final double size;
  final double borderRadius;
  final Animation<double>? pulse;

  @override
  Widget build(BuildContext context) {
    Widget buildFrame(double p) {
      return Transform.scale(
        scale: 1.0 + 0.03 * p,
        child: Container(
          width: size,
          height: size,
          decoration: ShapeDecoration(
            shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius),
              side: BorderSide(
                color: Color.lerp(
                  ArenaColors.gold,
                  ArenaColors.goldHighlight,
                  p,
                )!,
                width: 2.0,
              ),
            ),
            shadows: [
              BoxShadow(
                color: ArenaColors.gold.withValues(alpha: 0.34 + 0.20 * p),
                blurRadius: 22 + 12 * p,
                spreadRadius: 1 + 2 * p,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.72),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: ClipPath(
            clipper: ShapeBorderClipper(
              shape: BeveledRectangleBorder(
                borderRadius: BorderRadius.circular(borderRadius),
              ),
            ),
            child: Transform.scale(
              scale: 1.18,
              child: Image.asset(
                ArenaAssets.crestEmblem,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: ArenaColors.panelElevated,
                  alignment: Alignment.center,
                  child: Text(
                    '10',
                    style: ArenaText.display(
                      size: size * 0.5,
                      color: ArenaColors.goldSoft,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (pulse == null) return buildFrame(0.35);
    return AnimatedBuilder(
      animation: pulse!,
      builder: (_, __) => buildFrame(Curves.easeInOut.transform(pulse!.value)),
    );
  }
}

/// Sharp chamfered tactical panel with glowing top accent slash stripe.
class RoyalPanel extends StatelessWidget {
  const RoyalPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = 12,
    this.goldBorder = true,
    this.accentColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final bool goldBorder;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? (goldBorder ? ArenaColors.gold : ArenaColors.emerald);
    return Container(
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ArenaColors.panelElevated.withValues(alpha: 0.90),
            ArenaColors.panel.withValues(alpha: 0.94),
          ],
        ),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          side: BorderSide(
            color: goldBorder
                ? accent.withValues(alpha: 0.45)
                : ArenaColors.cream.withValues(alpha: 0.14),
            width: 1.2,
          ),
        ),
        shadows: [
          if (goldBorder)
            BoxShadow(
              color: accent.withValues(alpha: 0.12),
              blurRadius: 24,
              spreadRadius: 0.5,
            ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.62),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Top razor accent slash bar
          if (goldBorder)
            Positioned(
              top: 0,
              left: borderRadius,
              right: borderRadius,
              child: Container(
                height: 2.2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      accent,
                      ArenaColors.emerald.withValues(alpha: 0.65),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Blazing skewed/beveled esports action button with tactile 3D strike lip.
class RoyalGoldButton extends StatefulWidget {
  const RoyalGoldButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.primary = true,
    this.loading = false,
    this.height = 56,
    this.labelWidget,
    this.shimmer,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget? labelWidget;
  final IconData? icon;
  final bool primary;
  final bool loading;
  final double height;
  final bool? shimmer;

  @override
  State<RoyalGoldButton> createState() => _RoyalGoldButtonState();
}

class _RoyalGoldButtonState extends State<RoyalGoldButton> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = !widget.loading && widget.onTap != null;
    final useShimmer = widget.shimmer ?? (widget.primary && enabled);
    final fg = widget.primary ? ArenaColors.ink : ArenaColors.cream;

    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.loading)
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
          )
        else if (widget.icon != null) ...[
          Icon(widget.icon, size: 22, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: widget.labelWidget ??
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    (widget.loading ? 'PLEASE WAIT…' : widget.label).toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    style: ArenaText.display(
                      size: 18,
                      weight: FontWeight.w900,
                      letterSpacing: 1.2,
                      color: fg,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ),
        ),
      ],
    );

    final bevelHeight = _pressed ? 1.0 : (widget.primary ? 4.0 : 2.5);
    final shiftY = _pressed ? (widget.primary ? 3.0 : 1.5) : 0.0;

    return MouseRegion(
      onEnter: enabled ? (_) => setState(() => _hovered = true) : null,
      onExit: (_) => setState(() => _hovered = false),
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: () {
          if (_pressed) setState(() => _pressed = false);
        },
        onTap: enabled ? widget.onTap : null,
        child: Transform(
          transform: Matrix4.skewX(-0.14),
          alignment: Alignment.center,
          child: AnimatedContainer(
            duration: Duration(milliseconds: _pressed ? 65 : 150),
            curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
            transform: Matrix4.translationValues(0, shiftY, 0),
            width: double.infinity,
            height: widget.height,
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: widget.primary
                      ? ArenaColors.goldDeep
                      : ArenaColors.emeraldDeep.withValues(alpha: 0.7),
                  offset: Offset(0, bevelHeight),
                  blurRadius: 0,
                ),
                if (widget.primary && enabled)
                  BoxShadow(
                    color: ArenaColors.gold
                        .withValues(alpha: _hovered ? 0.56 : 0.34),
                    blurRadius: _hovered ? 26 : 16,
                    spreadRadius: _hovered ? 1.5 : 0.0,
                    offset: const Offset(0, 4),
                  ),
              ],
            ),
            child: ArenaShimmer(
              enabled: useShimmer,
              borderRadius: 4,
              intensity: 0.38,
              child: Container(
                decoration: BoxDecoration(
                  gradient: widget.primary
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: _hovered
                              ? const [
                                  ArenaColors.goldHighlight,
                                  ArenaColors.goldSoft,
                                  Color(0xFFFF6D00),
                                ]
                              : const [
                                  ArenaColors.goldSoft,
                                  ArenaColors.gold,
                                  Color(0xFFFF5E1A),
                                ],
                        )
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: _hovered
                              ? const [
                                  ArenaColors.panelElevated,
                                  ArenaColors.feltLight,
                                ]
                              : const [
                                  ArenaColors.panelLight,
                                  ArenaColors.inkSoft,
                                ],
                        ),
                  border: Border.all(
                    color: widget.primary
                        ? ArenaColors.goldHighlight.withValues(alpha: 0.85)
                        : ArenaColors.emerald
                            .withValues(alpha: _hovered ? 0.90 : 0.55),
                    width: 1.4,
                  ),
                ),
                child: Center(
                  child: Transform(
                    transform: Matrix4.skewX(0.14),
                    alignment: Alignment.center,
                    child: content,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Massive italic condensed esports display marquee with angled twin slashes.
class RoyalTitle extends StatelessWidget {
  const RoyalTitle(
    this.text, {
    super.key,
    this.fontSize = 40,
    this.letterSpacing = 1.6,
    this.subtitle,
  });

  final String text;
  final double fontSize;
  final double letterSpacing;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ShaderMask(
          shaderCallback: (bounds) =>
              ArenaColors.goldGradient.createShader(bounds),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              text.toUpperCase(),
              textAlign: TextAlign.center,
              style: ArenaText.display(
                size: fontSize,
                weight: FontWeight.w900,
                color: Colors.white,
                height: 0.94,
                letterSpacing: letterSpacing,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform(
              transform: Matrix4.skewX(-0.35),
              child: Container(width: 44, height: 3, color: ArenaColors.gold),
            ),
            const SizedBox(width: 6),
            Transform(
              transform: Matrix4.skewX(-0.35),
              child: Container(width: 14, height: 3, color: ArenaColors.emerald),
            ),
            const SizedBox(width: 6),
            Transform(
              transform: Matrix4.skewX(-0.35),
              child: Container(width: 8, height: 3, color: ArenaColors.ruby),
            ),
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: ArenaText.ui(
              size: 13,
              weight: FontWeight.w600,
              letterSpacing: 0.6,
              color: ArenaColors.creamMuted,
            ),
          ),
        ],
      ],
    );
  }
}
