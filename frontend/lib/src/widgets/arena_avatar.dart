import 'package:flutter/material.dart';

import '../services/avatar_service.dart';
import '../theme.dart';

/// Renders an esports avatar preset inside a crisp circular or beveled frame.
class ArenaAvatarArt extends StatelessWidget {
  const ArenaAvatarArt({
    super.key,
    required this.preset,
    required this.size,
    this.circular = true,
  });

  final AvatarPreset preset;
  final double size;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    final Widget art = preset.imageAsset != null
        ? Transform.scale(
            scale: 1.16,
            child: Image.asset(
              preset.imageAsset!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.2),
              errorBuilder: (_, __, ___) => _VectorAvatar(
                kind: 'spade',
                accent: preset.accent,
                size: size,
              ),
            ),
          )
        : _VectorAvatar(
            kind: preset.vectorKind ?? 'spade',
            accent: preset.accent,
            size: size,
          );

    if (circular) {
      return ClipOval(
        child: SizedBox(width: size, height: size, child: art),
      );
    }
    return ClipPath(
      clipper: ShapeBorderClipper(
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(size * 0.18),
        ),
      ),
      child: SizedBox(width: size, height: size, child: art),
    );
  }
}

class _VectorAvatar extends StatelessWidget {
  const _VectorAvatar({
    required this.kind,
    required this.accent,
    required this.size,
  });

  final String kind;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.25),
          radius: 0.95,
          colors: [
            accent.withValues(alpha: 0.34),
            ArenaColors.panelElevated,
            ArenaColors.ink,
          ],
        ),
      ),
      child: CustomPaint(
        size: Size(size, size),
        painter: _EsportsAvatarPainter(kind: kind, accent: accent),
      ),
    );
  }
}

class _EsportsAvatarPainter extends CustomPainter {
  _EsportsAvatarPainter({required this.kind, required this.accent});
  final String kind;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    final dark = Paint()..color = const Color(0xFF0A0F1A);
    final rim = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.045).clamp(1.2, 3.2);
    final glowFill = Paint()..color = accent;
    final whiteEye = Paint()..color = const Color(0xFFFFFCF0);

    switch (kind) {
      case 'kitsune':
        // Fox ears + stylized cyber mask
        final mask = Path()
          ..moveTo(cx, h * 0.84)
          ..lineTo(w * 0.22, h * 0.48)
          ..lineTo(w * 0.24, h * 0.16)
          ..lineTo(w * 0.42, h * 0.33)
          ..lineTo(w * 0.58, h * 0.33)
          ..lineTo(w * 0.76, h * 0.16)
          ..lineTo(w * 0.78, h * 0.48)
          ..close();
        canvas.drawPath(mask, dark);
        canvas.drawPath(mask, rim);
        // Slanted glowing eyes
        final lEye = Path()
          ..moveTo(w * 0.31, h * 0.49)
          ..lineTo(w * 0.46, h * 0.56)
          ..lineTo(w * 0.33, h * 0.58)
          ..close();
        final rEye = Path()
          ..moveTo(w * 0.69, h * 0.49)
          ..lineTo(w * 0.54, h * 0.56)
          ..lineTo(w * 0.67, h * 0.58)
          ..close();
        canvas.drawPath(lEye, glowFill);
        canvas.drawPath(rEye, glowFill);
        // Forehead circuit diamond
        final gem = Path()
          ..moveTo(cx, h * 0.35)
          ..lineTo(cx + w * 0.055, h * 0.43)
          ..lineTo(cx, h * 0.50)
          ..lineTo(cx - w * 0.055, h * 0.43)
          ..close();
        canvas.drawPath(gem, Paint()..color = ArenaColors.emerald);

      case 'viper':
        // Hooded silhouette + razor visor monocle
        final hood = Path()
          ..moveTo(cx, h * 0.14)
          ..lineTo(w * 0.80, h * 0.40)
          ..lineTo(w * 0.84, h * 0.86)
          ..lineTo(w * 0.16, h * 0.86)
          ..lineTo(w * 0.20, h * 0.40)
          ..close();
        canvas.drawPath(hood, dark);
        canvas.drawPath(hood, rim);
        // Angled tactical visor across face
        final visor = Path()
          ..moveTo(w * 0.26, h * 0.46)
          ..lineTo(w * 0.74, h * 0.43)
          ..lineTo(w * 0.70, h * 0.56)
          ..lineTo(w * 0.30, h * 0.58)
          ..close();
        canvas.drawPath(visor, glowFill);
        canvas.drawLine(
          Offset(w * 0.34, h * 0.51),
          Offset(w * 0.66, h * 0.49),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.75)
            ..strokeWidth = (w * 0.03).clamp(1.0, 2.2),
        );
        // Jaw chevron
        final jaw = Path()
          ..moveTo(w * 0.34, h * 0.69)
          ..lineTo(cx, h * 0.78)
          ..lineTo(w * 0.66, h * 0.69);
        canvas.drawPath(jaw, rim);

      case 'phantom':
        // Armored knight helm + burning gold slit eyes
        final helm = Path()
          ..moveTo(cx, h * 0.12)
          ..lineTo(w * 0.76, h * 0.30)
          ..lineTo(w * 0.72, h * 0.70)
          ..lineTo(cx, h * 0.88)
          ..lineTo(w * 0.28, h * 0.70)
          ..lineTo(w * 0.24, h * 0.30)
          ..close();
        canvas.drawPath(helm, dark);
        canvas.drawPath(helm, rim);
        // Crest fin
        canvas.drawLine(
          Offset(cx, h * 0.12),
          Offset(cx, h * 0.44),
          rim,
        );
        // Glowing gold eyes
        canvas.drawRect(
          Rect.fromCenter(center: Offset(w * 0.38, h * 0.52), width: w * 0.14, height: h * 0.065),
          whiteEye,
        );
        canvas.drawRect(
          Rect.fromCenter(center: Offset(w * 0.62, h * 0.52), width: w * 0.14, height: h * 0.065),
          whiteEye,
        );
        // Lower crimson slash
        canvas.drawLine(
          Offset(w * 0.36, h * 0.68),
          Offset(w * 0.64, h * 0.68),
          Paint()
            ..color = ArenaColors.ruby
            ..strokeWidth = (w * 0.04).clamp(1.2, 3.0),
        );

      case 'phoenix':
        // Twin razor wings + solar diamond core
        final lWing = Path()
          ..moveTo(cx - w * 0.06, cy)
          ..lineTo(w * 0.14, h * 0.24)
          ..lineTo(w * 0.22, h * 0.56)
          ..lineTo(w * 0.34, h * 0.72)
          ..close();
        final rWing = Path()
          ..moveTo(cx + w * 0.06, cy)
          ..lineTo(w * 0.86, h * 0.24)
          ..lineTo(w * 0.78, h * 0.56)
          ..lineTo(w * 0.66, h * 0.72)
          ..close();
        canvas.drawPath(lWing, glowFill);
        canvas.drawPath(rWing, glowFill);
        final core = Path()
          ..moveTo(cx, h * 0.20)
          ..lineTo(cx + w * 0.16, cy)
          ..lineTo(cx, h * 0.82)
          ..lineTo(cx - w * 0.16, cy)
          ..close();
        canvas.drawPath(core, Paint()..color = ArenaColors.goldHighlight);
        canvas.drawPath(core, rim);

      default: // spade
        final spade = Path()
          ..moveTo(cx, h * 0.18)
          ..cubicTo(w * 0.88, h * 0.44, w * 0.82, h * 0.74, cx + w * 0.06, h * 0.66)
          ..lineTo(cx + w * 0.14, h * 0.82)
          ..lineTo(cx - w * 0.14, h * 0.82)
          ..lineTo(cx - w * 0.06, h * 0.66)
          ..cubicTo(w * 0.18, h * 0.74, w * 0.12, h * 0.44, cx, h * 0.18)
          ..close();
        canvas.drawPath(spade, glowFill);
        canvas.drawPath(
          spade,
          Paint()
            ..color = ArenaColors.goldHighlight
            ..style = PaintingStyle.stroke
            ..strokeWidth = (w * 0.032).clamp(1.0, 2.4),
        );
        // Inner dark chevron star
        final star = Path()
          ..moveTo(cx, h * 0.40)
          ..lineTo(cx + w * 0.08, h * 0.50)
          ..lineTo(cx, h * 0.60)
          ..lineTo(cx - w * 0.08, h * 0.50)
          ..close();
        canvas.drawPath(star, dark);
    }
  }

  @override
  bool shouldRepaint(_EsportsAvatarPainter old) =>
      old.kind != kind || old.accent != accent;
}
