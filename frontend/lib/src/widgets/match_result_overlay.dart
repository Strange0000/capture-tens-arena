import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import '../models/match_state.dart';
import '../models/rank_info.dart';
import '../services/audio_service.dart';
import '../theme.dart';
import 'arena_fx.dart';
import 'royal_widgets.dart';

/// Velvet Crown post-match result dialog.
///
/// Features our bespoke golden trophy crest with spinning sunburst rays
/// on victory, animated Four Tens medallions, tabular score roll-up,
/// ranked MMR delta badge, Add Friend actions, and a sticky bottom footer
/// so `Home` / `Play Again` are always visible and tappable.
class MatchResultOverlay extends StatefulWidget {
  const MatchResultOverlay({
    super.key,
    required this.match,
    required this.myTeam,
    required this.onPlayAgain,
    required this.onHome,
    this.rankUpdate,
    this.currentUserId,
    this.isFriend,
    this.onAddFriend,
  });

  final MatchState match;
  final String myTeam;
  final VoidCallback onPlayAgain;
  final VoidCallback onHome;
  final Map<String, dynamic>? rankUpdate;
  final String? currentUserId;
  final bool Function(String? userId)? isFriend;
  final void Function(String userId, String username)? onAddFriend;

  @override
  State<MatchResultOverlay> createState() => _MatchResultOverlayState();
}

class _MatchResultOverlayState extends State<MatchResultOverlay>
    with TickerProviderStateMixin {
  late final ConfettiController _confetti;
  late final AnimationController _anim;
  late final Animation<double> _scale;
  late final AnimationController _glowCtrl;
  late final Animation<double> _glowAnim;
  late final AnimationController _rayCtrl;
  late final AnimationController _countCtrl;
  late final Animation<double> _countAnim;
  late final AnimationController _flashCtrl;
  final Set<String> _pendingSentRequests = {};

  bool get _won => widget.match.winnerTeam == widget.myTeam;

  String get _winReason {
    final winner = widget.match.winnerTeam;
    if (winner == null) return '';
    final w = winner == 'A' ? widget.match.captures.a : widget.match.captures.b;
    final l = winner == 'A' ? widget.match.captures.b : widget.match.captures.a;
    if (w.tens > l.tens) {
      return _won
          ? 'Your team captured the most tens.'
          : 'They captured the most tens.';
    }
    if (w.cards > l.cards) {
      return _won
          ? 'Tens tied ${w.tens}–${l.tens} — you won on cards captured.'
          : 'Tens tied ${w.tens}–${l.tens} — they won on cards captured.';
    }
    return _won
        ? 'Tens and cards tied — you won on aces.'
        : 'Tens and cards tied — they won on aces.';
  }

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
    _scale = CurvedAnimation(parent: _anim, curve: Curves.easeOutBack);

    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _glowAnim = Tween<double>(begin: 0.35, end: 1.0).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );

    _rayCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    if (_won) _rayCtrl.repeat();

    _countCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
    _countAnim =
        CurvedAnimation(parent: _countCtrl, curve: Curves.easeOutCubic);

    _flashCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );

    _confetti = ConfettiController(duration: const Duration(seconds: 5));

    if (_won) {
      _flashCtrl.forward().then((_) {
        if (mounted) _flashCtrl.reverse();
      });
      Future.delayed(const Duration(milliseconds: 180), () {
        if (mounted) _confetti.play();
      });
      AudioService.instance.playMatchWin();
      AudioService.instance.hapticHeavy();
    } else {
      AudioService.instance.playMatchLose();
      AudioService.instance.hapticMedium();
    }
    _anim.forward();
    Future.delayed(const Duration(milliseconds: 320), () {
      if (mounted) _countCtrl.forward();
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _glowCtrl.dispose();
    _rayCtrl.dispose();
    _countCtrl.dispose();
    _flashCtrl.dispose();
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final winner = widget.match.winnerTeam;
    final a = widget.match.captures.a;
    final b = widget.match.captures.b;
    final ru = widget.rankUpdate;
    final myTens = widget.myTeam == 'A' ? a.tens : b.tens;
    final oppTens = widget.myTeam == 'A' ? b.tens : a.tens;

    return Stack(
      children: [
        // Backdrop
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.2),
                radius: 1.15,
                colors: [
                  (_won ? ArenaColors.felt : ArenaColors.rubyDeep)
                      .withValues(alpha: 0.42),
                  ArenaColors.ink.withValues(alpha: 0.94),
                ],
              ),
            ),
          ),
        ),

        // Golden flash on victory
        if (_won)
          AnimatedBuilder(
            animation: _flashCtrl,
            builder: (context, _) => Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: ArenaColors.gold
                        .withValues(alpha: _flashCtrl.value * 0.16),
                  ),
                ),
              ),
            ),
          ),

        // Confetti burst (non-interactive)
        if (_won)
          IgnorePointer(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confetti,
                blastDirectionality: BlastDirectionality.explosive,
                numberOfParticles: 34,
                colors: const [
                  ArenaColors.goldHighlight,
                  ArenaColors.gold,
                  ArenaColors.emerald,
                  ArenaColors.cream,
                  ArenaColors.ruby,
                ],
                gravity: 0.18,
                emissionFrequency: 0.06,
                maxBlastForce: 18,
                minBlastForce: 6,
              ),
            ),
          ),

        // Result card with sticky footer buttons
        Center(
          child: ScaleTransition(
            scale: _scale,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 440,
                maxHeight: MediaQuery.sizeOf(context).height * 0.88,
              ),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 18),
                decoration: ShapeDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      ArenaColors.panelElevated.withValues(alpha: 0.98),
                      ArenaColors.panel.withValues(alpha: 0.98),
                    ],
                  ),
                  shape: BeveledRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: _won
                          ? ArenaColors.gold
                          : ArenaColors.ruby.withValues(alpha: 0.65),
                      width: _won ? 2.2 : 1.6,
                    ),
                  ),
                  shadows: [
                    if (_won)
                      BoxShadow(
                        color: ArenaColors.gold.withValues(alpha: 0.34),
                        blurRadius: 50,
                        spreadRadius: 5,
                      ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.80),
                      blurRadius: 34,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Trophy crest with subtle rotating rays on win
                            SizedBox(
                              width: 112,
                              height: 112,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  if (_won)
                                    AnimatedBuilder(
                                      animation: _rayCtrl,
                                      builder: (_, __) => Transform.rotate(
                                        angle: _rayCtrl.value * 2 * math.pi,
                                        child: CustomPaint(
                                          size: const Size(112, 112),
                                          painter: _SunburstPainter(),
                                        ),
                                      ),
                                    ),
                                  AnimatedBuilder(
                                    animation: _glowAnim,
                                    builder: (context, child) => Container(
                                      width: 88,
                                      height: 88,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(
                                          color: (_won
                                                  ? ArenaColors.gold
                                                  : ArenaColors.ruby)
                                              .withValues(alpha: 0.55),
                                          width: 1.6,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: (_won
                                                    ? ArenaColors.gold
                                                    : ArenaColors.ruby)
                                                .withValues(
                                              alpha: _glowAnim.value * 0.42,
                                            ),
                                            blurRadius: 24 + _glowAnim.value * 14,
                                            spreadRadius: 2,
                                          ),
                                        ],
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: child,
                                    ),
                                    child: _won
                                        ? Image.asset(
                                            ArenaAssets.victoryTrophy,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                              Icons.emoji_events_rounded,
                                              size: 52,
                                              color: ArenaColors.gold,
                                            ),
                                          )
                                        : Container(
                                            color: ArenaColors.inkSoft,
                                            alignment: Alignment.center,
                                            child: const Icon(
                                              Icons.shield_outlined,
                                              size: 46,
                                              color: ArenaColors.ruby,
                                            ),
                                          ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Victory / Defeated marquee (exact 'Victory!' string preserved for tests)
                            _won
                                ? ShaderMask(
                                    shaderCallback: (bounds) =>
                                        ArenaColors.goldGradient
                                            .createShader(bounds),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      child: Text(
                                        'Victory!',
                                        style: ArenaText.display(
                                          size: 40,
                                          weight: FontWeight.w900,
                                          color: Colors.white,
                                          letterSpacing: 1.4,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ),
                                  )
                                : Text(
                                    'Defeated',
                                    style: ArenaText.display(
                                      size: 38,
                                      weight: FontWeight.w900,
                                      color: ArenaColors.cream,
                                      letterSpacing: 1.2,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                            const SizedBox(height: 4),
                            Text(
                              _winReason,
                              style: ArenaText.ui(
                                size: 13,
                                color: ArenaColors.creamMuted,
                                weight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            if (winner != null) ...[
                              const SizedBox(height: 8),
                              FourTensTracker(
                                myTens: myTens,
                                oppTens: oppTens,
                              ),
                            ],

                            // Ranked MMR delta
                            if (ru != null && widget.match.mode == 'ranked') ...[
                              const SizedBox(height: 14),
                              _RankChangeWidget(rankUpdate: ru),
                            ],

                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: ArenaColors.inkSoft.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: ArenaColors.gold.withValues(alpha: 0.16),
                                ),
                              ),
                              child: Builder(
                                builder: (context) {
                                  final partner = widget.match.players
                                      .where((p) =>
                                          p.team == widget.myTeam &&
                                          p.userId != widget.currentUserId)
                                      .firstOrNull
                                      ?.username;
                                  final myTeamLabel = partner != null
                                      ? 'You & $partner'
                                      : 'Your Team';
                                  final opps = widget.match.players
                                      .where((p) => p.team != widget.myTeam)
                                      .map((p) => p.username)
                                      .join(' & ');
                                  final oppLabel =
                                      opps.isNotEmpty ? opps : 'Opponents';

                                  return AnimatedBuilder(
                                    animation: _countAnim,
                                    builder: (context, _) => Row(
                                      children: [
                                        _ScoreCol(
                                          label: widget.myTeam == 'A'
                                              ? myTeamLabel
                                              : oppLabel,
                                          captures: a,
                                          highlight: winner == 'A',
                                          isMyTeam: widget.myTeam == 'A',
                                          progress: _countAnim.value,
                                        ),
                                        const SizedBox(width: 14),
                                        Container(
                                          width: 1,
                                          height: 82,
                                          color: ArenaColors.gold
                                              .withValues(alpha: 0.14),
                                        ),
                                        const SizedBox(width: 14),
                                        _ScoreCol(
                                          label: widget.myTeam == 'B'
                                              ? myTeamLabel
                                              : oppLabel,
                                          captures: b,
                                          highlight: winner == 'B',
                                          isMyTeam: widget.myTeam == 'B',
                                          progress: _countAnim.value,
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),

                            // Players in this match (exact test strings preserved)
                            Builder(
                              builder: (context) {
                                final otherHumans = widget.match.players
                                    .where((p) =>
                                        !p.isBot &&
                                        p.userId != widget.currentUserId &&
                                        p.userId.isNotEmpty)
                                    .toList();
                                if (otherHumans.isEmpty) {
                                  return const SizedBox.shrink();
                                }

                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const SizedBox(height: 16),
                                    const Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        'PLAYERS IN THIS MATCH',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: ArenaColors.creamMuted,
                                          letterSpacing: 1.2,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ...otherHumans.map((p) {
                                      final alreadyFriend =
                                          widget.isFriend?.call(p.userId) ==
                                              true;
                                      final sent = _pendingSentRequests
                                          .contains(p.userId);
                                      final isTeammate =
                                          p.team == widget.myTeam;

                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 7),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 7,
                                          ),
                                          decoration: BoxDecoration(
                                            color: ArenaColors.panelLight
                                                .withValues(alpha: 0.7),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: (isTeammate
                                                      ? ArenaColors.emerald
                                                      : ArenaColors.ruby)
                                                  .withValues(alpha: 0.25),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              CircleAvatar(
                                                radius: 14,
                                                backgroundColor: (isTeammate
                                                        ? ArenaColors.emerald
                                                        : ArenaColors.ruby)
                                                    .withValues(alpha: 0.18),
                                                child: Text(
                                                  p.username.isEmpty
                                                      ? '?'
                                                      : p.username[0]
                                                          .toUpperCase(),
                                                  style: ArenaText.ui(
                                                    size: 12,
                                                    weight: FontWeight.w800,
                                                    color: isTeammate
                                                        ? ArenaColors.emerald
                                                        : const Color(0xFFFF8F8F),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      p.username,
                                                      style: ArenaText.ui(
                                                        color: ArenaColors.cream,
                                                        size: 12.5,
                                                        weight: FontWeight.w700,
                                                      ),
                                                    ),
                                                    Text(
                                                      isTeammate
                                                          ? 'Teammate (Team ${p.team})'
                                                          : 'Opponent (Team ${p.team})',
                                                      style: ArenaText.ui(
                                                        color: ArenaColors
                                                            .creamMuted
                                                            .withValues(
                                                                alpha: 0.65),
                                                        size: 10.5,
                                                        weight: FontWeight.w500,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (alreadyFriend)
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 9,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: ArenaColors.emerald
                                                        .withValues(alpha: 0.16),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: const Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.check_rounded,
                                                        size: 13,
                                                        color:
                                                            ArenaColors.emerald,
                                                      ),
                                                      SizedBox(width: 4),
                                                      Text(
                                                        'Friends',
                                                        style: TextStyle(
                                                          color: ArenaColors
                                                              .emerald,
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                )
                                              else if (sent)
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 9,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: ArenaColors.cream
                                                        .withValues(alpha: 0.08),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: const Text(
                                                    'Request Sent',
                                                    style: TextStyle(
                                                      color: ArenaColors
                                                          .creamMuted,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                )
                                              else
                                                ElevatedButton.icon(
                                                  style:
                                                      ElevatedButton.styleFrom(
                                                    backgroundColor: ArenaColors
                                                        .gold
                                                        .withValues(alpha: 0.16),
                                                    foregroundColor:
                                                        ArenaColors.goldSoft,
                                                    elevation: 0,
                                                    minimumSize:
                                                        const Size(0, 32),
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 4,
                                                    ),
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                      side: BorderSide(
                                                        color: ArenaColors.gold
                                                            .withValues(
                                                                alpha: 0.4),
                                                      ),
                                                    ),
                                                  ),
                                                  onPressed: () {
                                                    widget.onAddFriend?.call(
                                                      p.userId,
                                                      p.username,
                                                    );
                                                    setState(() =>
                                                        _pendingSentRequests
                                                            .add(p.userId));
                                                  },
                                                  icon: const Icon(
                                                    Icons.person_add_rounded,
                                                    size: 13,
                                                  ),
                                                  label: const Text(
                                                    'Add Friend',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Sticky tactile footer buttons
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 10, 22, 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: RoyalGoldButton(
                              label: 'Home',
                              primary: false,
                              height: 50,
                              onTap: () {
                                debugPrint('[Result] Home tapped');
                                widget.onHome();
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: RoyalGoldButton(
                              label: 'Play Again',
                              primary: true,
                              height: 50,
                              icon: Icons.replay_rounded,
                              onTap: () {
                                debugPrint('[Result] Play Again tapped');
                                widget.onPlayAgain();
                              },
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
      ],
    );
  }
}

class _SunburstPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = ArenaColors.gold.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    const rays = 12;
    final r = size.width * 0.56;
    for (var i = 0; i < rays; i++) {
      final a1 = (i / rays) * math.pi * 2;
      final a2 = a1 + (math.pi / rays) * 0.55;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(center.dx + math.cos(a1) * r, center.dy + math.sin(a1) * r)
        ..lineTo(center.dx + math.cos(a2) * r, center.dy + math.sin(a2) * r)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RankChangeWidget extends StatelessWidget {
  const _RankChangeWidget({required this.rankUpdate});
  final Map<String, dynamic> rankUpdate;

  @override
  Widget build(BuildContext context) {
    final oldMmr = rankUpdate['oldMmr'] as int? ?? 0;
    final newMmr = rankUpdate['newMmr'] as int? ?? 0;
    final delta = rankUpdate['mmrDelta'] as int? ?? 0;
    final gained = delta >= 0;

    final oldRank = RankInfo.fromMmr(oldMmr);
    final newRank = RankInfo.fromMmr(newMmr);
    final tierChanged = oldRank.displayName != newRank.displayName;
    final accent = gained ? ArenaColors.goldSoft : ArenaColors.ruby;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          if (tierChanged) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(oldRank.icon, height: 24, width: 24),
                const SizedBox(width: 5),
                Text(
                  oldRank.displayName,
                  style: ArenaText.ui(
                    color: oldRank.color,
                    weight: FontWeight.w700,
                    size: 12.5,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_rounded, size: 16, color: accent),
                const SizedBox(width: 8),
                Image.asset(newRank.icon, height: 24, width: 24),
                const SizedBox(width: 5),
                Text(
                  newRank.displayName,
                  style: ArenaText.ui(
                    color: newRank.color,
                    weight: FontWeight.w800,
                    size: 12.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          Text(
            '${gained ? "+" : ""}$delta MMR',
            style: ArenaText.ui(
              size: 22,
              weight: FontWeight.w800,
              color: accent,
              tabular: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreCol extends StatelessWidget {
  const _ScoreCol({
    required this.label,
    required this.captures,
    required this.highlight,
    required this.isMyTeam,
    required this.progress,
  });

  final String label;
  final TeamCaptures captures;
  final bool highlight;
  final bool isMyTeam;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final headerColor = highlight
        ? ArenaColors.goldSoft
        : (isMyTeam ? ArenaColors.emerald : ArenaColors.creamMuted);
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: ArenaText.ui(
              weight: FontWeight.w800,
              size: 13,
              color: headerColor,
            ),
          ),
          const SizedBox(height: 10),
          _AnimRow(
            label: '10s',
            value: captures.tens,
            highlight: highlight && captures.tens > 0,
            progress: progress,
          ),
          _AnimRow(
            label: 'Cards',
            value: captures.cards,
            highlight: false,
            progress: progress,
          ),
          _AnimRow(
            label: 'Aces',
            value: captures.aces,
            highlight: false,
            progress: progress,
          ),
        ],
      ),
    );
  }
}

class _AnimRow extends StatelessWidget {
  const _AnimRow({
    required this.label,
    required this.value,
    required this.highlight,
    required this.progress,
  });

  final String label;
  final int value;
  final bool highlight;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: ArenaText.ui(
              color: ArenaColors.creamMuted.withValues(alpha: 0.72),
              size: 12.5,
              weight: FontWeight.w600,
            ),
          ),
          Text(
            '${(value * progress).round()}',
            style: ArenaText.ui(
              weight: FontWeight.w800,
              size: 15,
              tabular: true,
              color: highlight ? ArenaColors.goldHighlight : ArenaColors.cream,
            ),
          ),
        ],
      ),
    );
  }
}
