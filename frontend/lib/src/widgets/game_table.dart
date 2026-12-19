import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/match_state.dart';
import '../services/avatar_service.dart';
import '../theme.dart';
import 'arena_avatar.dart';
import 'trick_area.dart';

/// Velvet Crown oval casino table.
///
/// Uses our bespoke woven emerald baize wool texture (`velvet_felt_texture.jpg`)
/// framed by an espresso mahogany padded armrest bolster and 24K brushed gold
/// pinstripe inlay, with a subtle embossed Trump-suit watermark in the center.
///
/// Preserves the explicit coordinate positioning + clamping guarantees from
/// Rounds 3–11 so player chips can never cover trick cards or clip off-edge.
class GameTable extends StatelessWidget {
  const GameTable({
    super.key,
    required this.match,
    required this.mySeat,
    this.tilt3d = false,
    this.onPlayerTap,
  });

  final MatchState match;
  final int mySeat;
  final bool tilt3d;
  final void Function(MatchPlayer player)? onPlayerTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final mobileLayout = constraints.maxWidth < 450;
        final landscapeCompact = constraints.maxWidth > constraints.maxHeight * 1.6 &&
            constraints.maxHeight < 270;
        final stackW = constraints.maxWidth;
        final stackH = constraints.maxHeight;
        final centreX = stackW / 2;
        final centreY = stackH / 2;
        final availableWidth = (stackW - (mobileLayout ? 12.0 : (landscapeCompact ? 28.0 : 32.0)))
            .clamp(100.0, double.infinity)
            .toDouble();
        final availableHeight = (stackH - (mobileLayout ? 8.0 : (landscapeCompact ? 4.0 : 16.0)))
            .clamp(100.0, double.infinity)
            .toDouble();

        var ovalWidth = math.min(
          availableWidth,
          availableHeight * (landscapeCompact ? 2.25 : 1.62),
        );
        var ovalHeight = ovalWidth * (landscapeCompact ? 0.46 : 0.60);
        if (ovalHeight > availableHeight * 0.92) {
          ovalHeight = availableHeight * 0.92;
          ovalWidth = ovalHeight / (landscapeCompact ? 0.46 : 0.60);
        }
        ovalHeight = math.max(landscapeCompact ? 128.0 : 160.0, ovalHeight);
        final ovalLeft = (stackW - ovalWidth) / 2;

        final trickScale = ovalHeight < 200
            ? 0.7
            : ovalHeight < 260
                ? 0.8
                : 1.0;
        final trickMetrics = trickAreaMetrics(stackW, scale: trickScale);
        final trickHalfH = trickMetrics.height / 2;

        final double chipH = ovalHeight < 200
            ? (mobileLayout ? 48.0 : 52.0)
            : (mobileLayout ? 54.0 : 60.0);
        final double chipW = mobileLayout
            ? 96.0
            : (ovalHeight < 200 ? 150.0 : 172.0);
        final double tbChipW = mobileLayout ? 136.0 : chipW;
        const double chipGap = 8.0;

        double chipHeightFor(MatchPlayer player) {
          final isActiveTurn = player.seat == match.currentTurnSeat;
          return isActiveTurn && match.turnDeadline != null ? chipH + 32 : chipH;
        }

        final topPlayer = match.players.firstWhere(
          (p) => (p.seat - mySeat + 4) % 4 == 2,
          orElse: () => match.players.first,
        );
        final bottomPlayer = match.players.firstWhere(
          (p) => (p.seat - mySeat + 4) % 4 == 0,
          orElse: () => match.players.first,
        );
        final double topChipTop = math.max(
          2.0,
          centreY - trickHalfH - chipGap - chipHeightFor(topPlayer),
        );
        final double topChipBottom = topChipTop + chipHeightFor(topPlayer);
        final double bottomChipTop = math.min(
          centreY + trickHalfH + chipGap,
          stackH - chipHeightFor(bottomPlayer) - 2,
        );

        double widthFor(MatchPlayer player) {
          final rel = (player.seat - mySeat + 4) % 4;
          return (rel == 0 || rel == 2) ? tbChipW : chipW;
        }

        Offset chipPosition(MatchPlayer player) {
          final relativeSeat = (player.seat - mySeat + 4) % 4;
          final double h = chipHeightFor(player);
          final double w = widthFor(player);
          double left;
          double top;
          switch (relativeSeat) {
            case 0:
              top = bottomChipTop;
              left = centreX - w / 2;
            case 2:
              top = topChipTop;
              left = centreX - w / 2;
            case 1:
              left = mobileLayout
                  ? stackW - w - 2
                  : ovalLeft + ovalWidth - w / 2;
              top = (centreY - h / 2).clamp(
                topChipBottom + 4,
                math.max(topChipBottom + 4, bottomChipTop - h - 4),
              );
            default:
              left = mobileLayout
                  ? 2.0
                  : ovalLeft - w / 2;
              top = (centreY - h / 2).clamp(
                topChipBottom + 4,
                math.max(topChipBottom + 4, bottomChipTop - h - 4),
              );
          }
          left = left.clamp(2.0, math.max(2.0, stackW - w - 2));
          return Offset(left, top);
        }

        // Active seat spotlight direction inside the oval
        final activeRel = (match.currentTurnSeat - mySeat + 4) % 4;
        final spotlightAlign = switch (activeRel) {
          0 => const Alignment(0, 0.72),
          1 => const Alignment(0.75, 0),
          2 => const Alignment(0, -0.72),
          _ => const Alignment(-0.75, 0),
        };

        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: mobileLayout ? 6 : 16,
            vertical: mobileLayout ? 4 : 8,
          ),
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // ── Oval table: Mahogany bolster + 24K gold inlay + real baize felt ──
              Center(
                child: Container(
                  width: ovalWidth,
                  height: ovalHeight,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.all(
                      Radius.elliptical(ovalWidth / 2, ovalHeight / 2),
                    ),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        ArenaColors.woodLight,
                        ArenaColors.wood,
                        ArenaColors.woodDark,
                        ArenaColors.woodDeep,
                      ],
                      stops: [0.0, 0.25, 0.72, 1.0],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.84),
                        blurRadius: 40,
                        offset: const Offset(0, 16),
                        spreadRadius: 2,
                      ),
                      BoxShadow(
                        color: ArenaColors.gold.withValues(alpha: 0.12),
                        blurRadius: 28,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(11),
                  child: Container(
                    padding: const EdgeInsets.all(2.8),
                    decoration: BoxDecoration(
                      borderRadius:
                          const BorderRadius.all(Radius.elliptical(999, 999)),
                      gradient: ArenaColors.goldBevelGradient,
                      boxShadow: [
                        BoxShadow(
                          color: ArenaColors.gold.withValues(alpha: 0.38),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius:
                          const BorderRadius.all(Radius.elliptical(999, 999)),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Base tactical midnight-teal arena surface
                          const ColoredBox(color: ArenaColors.felt),

                          // Real woven casino baize wool texture
                          Opacity(
                            opacity: 0.14,
                            child: Image.asset(
                              ArenaAssets.feltTexture,
                              fit: BoxFit.cover,
                              repeat: ImageRepeat.repeat,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
                            ),
                          ),

                          // Chandelier spotlight & deep rim bevel shadow
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: const Alignment(0, -0.15),
                                radius: 1.02,
                                colors: [
                                  ArenaColors.feltBright.withValues(alpha: 0.55),
                                  ArenaColors.felt.withValues(alpha: 0.28),
                                  ArenaColors.feltDark.withValues(alpha: 0.72),
                                  ArenaColors.ink.withValues(alpha: 0.85),
                                ],
                                stops: const [0.0, 0.42, 0.82, 1.0],
                              ),
                            ),
                          ),

                          // Soft warm spotlight tracking the active turn seat
                          if (match.phase == 'playing')
                            AnimatedAlign(
                              alignment: spotlightAlign,
                              duration: const Duration(milliseconds: 450),
                              curve: Curves.easeOutCubic,
                              child: Container(
                                width: ovalWidth * 0.44,
                                height: ovalHeight * 0.48,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      ArenaColors.gold.withValues(alpha: 0.16),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),

                          // Gold-embossed inner betting/trick oval rail + Trump watermark
                          Center(
                            child: Container(
                              width: ovalWidth * 0.62,
                              height: ovalHeight * 0.60,
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.all(
                                  Radius.elliptical(999, 999),
                                ),
                                border: Border.all(
                                  color: ArenaColors.gold.withValues(alpha: 0.22),
                                  width: 1.3,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  _watermarkSymbol(match.powerSuit),
                                  style: TextStyle(
                                    fontSize: ovalHeight * 0.26,
                                    color: ArenaColors.gold.withValues(alpha: 0.08),
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Subtle outer stitched ring inside bolster
                          Positioned.fill(
                            child: Container(
                              margin: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.all(
                                  Radius.elliptical(999, 999),
                                ),
                                border: Border.all(
                                  color: ArenaColors.gold.withValues(alpha: 0.12),
                                  width: 0.8,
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

              // ── Centre: trick cards only ──
              Center(
                child: Container(
                  width: ovalWidth * 0.78,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (match.currentTrick != null &&
                          (match.phase == 'playing' ||
                              match.phase == 'trick-resolving'))
                        TrickArea(
                          key: ValueKey(match.currentTrick!.index),
                          trick: match.currentTrick!,
                          powerSuit: match.powerSuit,
                          mySeat: mySeat,
                          scale: trickScale,
                        )
                      else
                        _TableCenterEmblem(
                          match: match,
                          isMyTurn: match.players.any(
                            (p) =>
                                p.seat == match.currentTurnSeat &&
                                p.seat == mySeat,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // ── Player chips anchored to the oval ──
              for (final player in match.players)
                Builder(
                  builder: (context) {
                    final pos = chipPosition(player);
                    final w = widthFor(player);
                    return Positioned(
                      left: pos.dx,
                      top: pos.dy,
                      width: w,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onPlayerTap != null
                            ? () => onPlayerTap!(player)
                            : null,
                        child: _PlayerChip(
                          player: player,
                          mySeat: mySeat,
                          active: player.seat == match.currentTurnSeat,
                          deadline: player.seat == match.currentTurnSeat
                              ? match.turnDeadline
                              : null,
                          isLead: match.currentTrick != null &&
                              match.currentTrick!.plays.isEmpty &&
                              player.seat == match.currentTurnSeat,
                          mobileLayout: mobileLayout,
                          avatarSize: ovalHeight < 200
                              ? 28.0
                              : mobileLayout
                                  ? 30.0
                                  : 38.0,
                          chipWidth: w,
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

String _watermarkSymbol(String? suit) {
  return switch (suit?.toLowerCase()) {
    'hearts' => '♥',
    'diamonds' => '♦',
    'clubs' => '♣',
    'spades' => '♠',
    _ => '10',
  };
}

class _TableCenterEmblem extends StatelessWidget {
  const _TableCenterEmblem({required this.match, required this.isMyTurn});
  final MatchState match;
  final bool isMyTurn;

  @override
  Widget build(BuildContext context) {
    if (match.phase == 'power-select') return const SizedBox.shrink();

    if (match.powerSuit != null) {
      return Text(
        isMyTurn ? 'Your turn — play a card' : 'Waiting for turn…',
        style: ArenaText.ui(
          size: 12,
          weight: isMyTurn ? FontWeight.w800 : FontWeight.w600,
          color: isMyTurn
              ? ArenaColors.goldSoft
              : ArenaColors.creamMuted.withValues(alpha: 0.45),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _PlayerChip extends StatelessWidget {
  const _PlayerChip({
    required this.player,
    required this.mySeat,
    required this.active,
    this.deadline,
    this.isLead = false,
    this.mobileLayout = false,
    this.avatarSize = 38.0,
    this.chipWidth = 160.0,
  });

  final MatchPlayer player;
  final int mySeat;
  final bool active;
  final int? deadline;
  final bool isLead;
  final bool mobileLayout;
  final double avatarSize;
  final double chipWidth;

  String _seatRole(int relativeSeat) {
    return switch (relativeSeat) {
      0 => 'You',
      2 => 'Partner',
      _ => 'Opp',
    };
  }

  Color _teamAccent(int relativeSeat) {
    return switch (relativeSeat) {
      0 || 2 => ArenaColors.emerald,
      _ => ArenaColors.ruby,
    };
  }

  @override
  Widget build(BuildContext context) {
    final relativeSeat = (player.seat - mySeat + 4) % 4;
    final isMyTeam = relativeSeat == 0 || relativeSeat == 2;
    final role = _seatRole(relativeSeat);
    final accent = _teamAccent(relativeSeat);
    final borderColor = !player.connected
        ? ArenaColors.danger.withValues(alpha: 0.85)
        : active
            ? ArenaColors.gold
            : accent.withValues(alpha: 0.42);

    if (active && deadline != null) {
      return _TimedChip(
        player: player,
        deadline: deadline!,
        role: role,
        accentColor: accent,
        borderColor: borderColor,
        isLead: isLead,
        isMyTeam: isMyTeam,
        avatarSize: avatarSize,
        chipWidth: chipWidth,
        isMe: relativeSeat == 0,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _AvatarCircle(
          player: player,
          accentColor: accent,
          borderColor: borderColor,
          active: active,
          isLead: isLead,
          size: avatarSize,
          isMe: relativeSeat == 0,
        ),
        const SizedBox(height: 3),
        _NamePill(
          player: player,
          role: role,
          accentColor: accent,
          isMyTeam: isMyTeam,
          maxWidth: chipWidth,
        ),
      ],
    );
  }
}

class _AvatarCircle extends StatelessWidget {
  const _AvatarCircle({
    required this.player,
    required this.accentColor,
    required this.borderColor,
    required this.active,
    required this.isLead,
    this.size = 38.0,
    this.timerProgress,
    this.timerColor,
    this.isMe = false,
  });

  final MatchPlayer player;
  final Color accentColor;
  final Color borderColor;
  final bool active;
  final bool isLead;
  final double size;
  final double? timerProgress;
  final Color? timerColor;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final initial =
        player.username.isNotEmpty ? player.username[0].toUpperCase() : '?';
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        if (timerProgress != null && timerColor != null)
          SizedBox(
            width: size + 8,
            height: size + 8,
            child: CircularProgressIndicator(
              value: timerProgress,
              strokeWidth: 2.8,
              backgroundColor: ArenaColors.ink.withValues(alpha: 0.65),
              valueColor: AlwaysStoppedAnimation<Color>(timerColor!),
            ),
          ),
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              center: Alignment(-0.25, -0.35),
              colors: [ArenaColors.panelElevated, ArenaColors.inkSoft],
            ),
            border: Border.all(
              color: active ? ArenaColors.goldSoft : borderColor,
              width: active ? 2.0 : 1.4,
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: (timerColor ?? ArenaColors.gold)
                          .withValues(alpha: 0.50),
                      blurRadius: 16,
                      spreadRadius: 1.5,
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.6),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.55),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Center(
            child: isMe
                ? ValueListenableBuilder<String>(
                    valueListenable: AvatarService.instance.selectedId,
                    builder: (_, id, __) => ArenaAvatarArt(
                      preset: AvatarCatalog.byId(id),
                      size: size - 3,
                      circular: true,
                    ),
                  )
                : player.isBot
                    ? ArenaAvatarArt(
                        preset: AvatarCatalog.forBot(player.username),
                        size: size - 3,
                        circular: true,
                      )
                    : Text(
                        initial,
                        style: ArenaText.display(
                          color: active ? ArenaColors.goldHighlight : accentColor,
                          size: size * 0.44,
                          weight: FontWeight.w900,
                          letterSpacing: 0,
                          height: 1.0,
                        ),
                      ),
          ),
        ),
        if (isLead)
          const Positioned(
            top: -5,
            right: -3,
            child: Icon(
              Icons.star_rounded,
              color: ArenaColors.goldSoft,
              size: 16,
            ),
          ),
      ],
    );
  }
}

class _NamePill extends StatelessWidget {
  const _NamePill({
    required this.player,
    required this.role,
    required this.accentColor,
    required this.isMyTeam,
    this.maxWidth = 172,
  });

  final MatchPlayer player;
  final String role;
  final Color accentColor;
  final bool isMyTeam;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: ArenaColors.inkSoft.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isMyTeam
              ? ArenaColors.emerald.withValues(alpha: 0.55)
              : ArenaColors.ruby.withValues(alpha: 0.48),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.62),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (maxWidth > 110) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                role,
                style: ArenaText.ui(
                  size: 8.5,
                  weight: FontWeight.w800,
                  color: isMyTeam ? ArenaColors.emerald : const Color(0xFFFF8F8F),
                  height: 1.1,
                ),
              ),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              player.username,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ArenaText.ui(
                color: ArenaColors.cream,
                size: 11,
                weight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(width: 5),
          const Icon(
            Icons.style_rounded,
            size: 11,
            color: ArenaColors.goldSoft,
          ),
          const SizedBox(width: 2),
          Text(
            '${player.cardCount}',
            style: ArenaText.ui(
              color: ArenaColors.goldSoft,
              size: 10.5,
              weight: FontWeight.w800,
              tabular: true,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimedChip extends StatefulWidget {
  const _TimedChip({
    required this.player,
    required this.deadline,
    required this.role,
    required this.accentColor,
    required this.borderColor,
    required this.isLead,
    required this.isMyTeam,
    this.avatarSize = 38.0,
    this.chipWidth = 172.0,
    this.isMe = false,
  });

  final MatchPlayer player;
  final int deadline;
  final String role;
  final Color accentColor;
  final Color borderColor;
  final bool isLead;
  final bool isMyTeam;
  final double avatarSize;
  final double chipWidth;
  final bool isMe;

  @override
  State<_TimedChip> createState() => _TimedChipState();
}

class _TimedChipState extends State<_TimedChip> {
  Timer? _timer;
  double _progress = 1.0;
  int _secondsLeft = 45;
  int? _deadlineSeen;
  int _totalMs = 45000;

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
  }

  void _tick() {
    final remainingMs = widget.deadline - DateTime.now().millisecondsSinceEpoch;
    if (_deadlineSeen != widget.deadline) {
      _deadlineSeen = widget.deadline;
      _totalMs = math.max(remainingMs, 1000);
    }
    if (!mounted) return;
    setState(() {
      _progress = (remainingMs / _totalMs).clamp(0.0, 1.0);
      _secondsLeft = (remainingMs / 1000).ceil().clamp(0, 99);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urgent = _secondsLeft <= 7;
    final timerColor = _progress > 0.4
        ? widget.accentColor
        : _progress > 0.2
            ? ArenaColors.goldSoft
            : ArenaColors.danger;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _AvatarCircle(
          player: widget.player,
          accentColor: widget.accentColor,
          borderColor: timerColor,
          active: true,
          isLead: widget.isLead,
          size: widget.avatarSize,
          timerProgress: _progress,
          timerColor: timerColor,
          isMe: widget.isMe,
        ),
        const SizedBox(height: 3),
        _NamePill(
          player: widget.player,
          role: widget.role,
          accentColor: widget.accentColor,
          isMyTeam: widget.isMyTeam,
          maxWidth: widget.chipWidth,
        ),
        const SizedBox(height: 3),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: urgent
                ? ArenaColors.rubyDeep.withValues(alpha: 0.90)
                : ArenaColors.inkSoft.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: timerColor.withValues(alpha: 0.6)),
          ),
          child: Text(
            '${_secondsLeft}s',
            style: ArenaText.ui(
              color: timerColor,
              size: 10,
              weight: FontWeight.w800,
              tabular: true,
              height: 1.05,
            ),
          ),
        ),
      ],
    );
  }
}
