import 'package:flutter/material.dart';

import '../models/match_state.dart';
import '../theme.dart';
import 'arena_fx.dart';

/// Velvet Crown centred floating scoreboard pill.
///
/// Features the signature [FourTensTracker] — 4 gleaming golden `10` coin
/// slots that ignite emerald-gold (Your Team) or ruby-bronze (Opponents)
/// as each 10 is captured — plus tabular score digits, Trump medallion,
/// trick progress bar, and a persistent tiebreaker line so the pill height
/// never jumps mid-trick.
class CapturesBar extends StatelessWidget {
  const CapturesBar({
    super.key,
    required this.captures,
    required this.completedTricks,
    this.myTeam = 'A',
    this.powerSuit,
    this.trickWinnerMessage,
    this.lastTrickWinnerLabel,
    this.teammateName,
    this.opponentNames,
    this.compactLandscape = false,
  });

  final MatchCaptures captures;
  final int completedTricks;
  final String myTeam;
  final String? powerSuit;
  final String? trickWinnerMessage;
  final String? teammateName;
  final String? opponentNames;
  final String? lastTrickWinnerLabel;
  final bool compactLandscape;

  @override
  Widget build(BuildContext context) {
    final sw = MediaQuery.sizeOf(context).width;
    final isMobile = sw < 450;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 8 : (compactLandscape ? 12 : 16),
        vertical: compactLandscape ? 2 : 4,
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: compactLandscape ? 780 : 680),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 10 : (compactLandscape ? 12 : 16),
              vertical: compactLandscape ? 4 : 7,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  ArenaColors.panelElevated.withValues(alpha: 0.96),
                  ArenaColors.panel.withValues(alpha: 0.96),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: ArenaColors.gold.withValues(alpha: 0.48),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: ArenaColors.gold.withValues(alpha: 0.12),
                  blurRadius: 20,
                  spreadRadius: 1,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.65),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ScoreRows(
                  captures: captures,
                  completedTricks: completedTricks,
                  myTeam: myTeam,
                  isMobile: isMobile,
                  powerSuit: powerSuit,
                  lastTrickWinnerLabel: lastTrickWinnerLabel,
                  tiebreakerText: _tiebreakerText(),
                  teammateName: teammateName,
                  opponentNames: opponentNames,
                  compactLandscape: compactLandscape,
                ),
                if (trickWinnerMessage != null) ...[
                  const SizedBox(height: 5),
                  Container(height: 1, color: ArenaColors.gold.withValues(alpha: 0.14)),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.workspace_premium_rounded,
                        size: 15,
                        color: ArenaColors.goldSoft,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          trickWinnerMessage!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: ArenaText.ui(
                            color: ArenaColors.goldSoft,
                            size: 12,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _tiebreakerText() {
    final isMyTeamA = myTeam == 'A';
    final myCards = isMyTeamA ? captures.a.cards : captures.b.cards;
    final oppCards = isMyTeamA ? captures.b.cards : captures.a.cards;
    final myAces = isMyTeamA ? captures.a.aces : captures.b.aces;
    final oppAces = isMyTeamA ? captures.b.aces : captures.a.aces;
    return 'Cards $myCards–$oppCards  ·  Aces $myAces–$oppAces';
  }
}

class _ScoreRows extends StatelessWidget {
  const _ScoreRows({
    required this.captures,
    required this.completedTricks,
    required this.myTeam,
    required this.isMobile,
    required this.powerSuit,
    required this.lastTrickWinnerLabel,
    required this.tiebreakerText,
    this.teammateName,
    this.opponentNames,
    this.compactLandscape = false,
  });

  final MatchCaptures captures;
  final int completedTricks;
  final String myTeam;
  final bool isMobile;
  final String? powerSuit;
  final String? lastTrickWinnerLabel;
  final String tiebreakerText;
  final String? teammateName;
  final String? opponentNames;
  final bool compactLandscape;

  @override
  Widget build(BuildContext context) {
    final isMyTeamA = myTeam == 'A';
    final myTens = isMyTeamA ? captures.a.tens : captures.b.tens;
    final oppTens = isMyTeamA ? captures.b.tens : captures.a.tens;
    final youLead = myTens > oppTens;
    final oppLeads = oppTens > myTens;
    final tensTied = myTens == oppTens;
    final trickNumber = (completedTricks + 1).clamp(1, 13);
    final progress = (completedTricks.clamp(0, 13)) / 13;
    final statusText = tensTied
        ? 'Tied'
        : youLead
            ? 'Leading'
            : 'Trailing';

    return Column(
      key: const ValueKey('score_card'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compactLandscape) ...[
          // Ultra-slim single-row HUD bar for landscape mobile phones (leaves room for big oval + 13-card hand)
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const _TeamDot(color: ArenaColors.emerald, label: 'You'),
              const SizedBox(width: 5),
              Text(
                '$myTens–$oppTens',
                style: ArenaText.ui(
                  size: 15,
                  weight: FontWeight.w800,
                  color: youLead ? ArenaColors.emerald : (oppLeads ? ArenaColors.ruby : ArenaColors.cream),
                  tabular: true,
                  height: 1.0,
                ),
              ),
              const SizedBox(width: 5),
              const _TeamDot(color: ArenaColors.ruby, label: 'Opp'),
              const SizedBox(width: 10),
              FourTensTracker(myTens: myTens, oppTens: oppTens, compact: true),
              const SizedBox(width: 10),
              if (powerSuit != null) ...[
                _TrumpChip(suit: powerSuit!),
                const SizedBox(width: 10),
              ],
              Text(
                'T$trickNumber/13',
                style: ArenaText.ui(
                  size: 11,
                  weight: FontWeight.w800,
                  color: ArenaColors.goldSoft,
                  tabular: true,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  tiebreakerText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ArenaText.ui(
                    size: 10,
                    weight: FontWeight.w600,
                    color: ArenaColors.creamMuted,
                    tabular: true,
                  ),
                ),
              ),
            ],
          ),
        ] else if (isMobile) ...[
          // Clean 2-tier mobile scoreboard — zero overlap on 360–440px phones
          Row(
            children: [
              const _TeamDot(color: ArenaColors.emerald, label: 'You'),
              const SizedBox(width: 5),
              Text(
                '$myTens',
                style: ArenaText.ui(
                  size: 18,
                  weight: FontWeight.w800,
                  height: 1.0,
                  tabular: true,
                  color: youLead
                      ? ArenaColors.emerald
                      : (oppLeads ? ArenaColors.creamMuted : ArenaColors.cream),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  '–',
                  style: ArenaText.ui(
                    size: 15,
                    color: ArenaColors.goldSoft,
                    weight: FontWeight.w800,
                    height: 1.0,
                  ),
                ),
              ),
              Text(
                '$oppTens',
                style: ArenaText.ui(
                  size: 18,
                  weight: FontWeight.w800,
                  height: 1.0,
                  tabular: true,
                  color: oppLeads
                      ? ArenaColors.ruby
                      : (youLead ? ArenaColors.creamMuted : ArenaColors.cream),
                ),
              ),
              const SizedBox(width: 5),
              const _TeamDot(color: ArenaColors.ruby, label: 'Opp'),
              const Spacer(),
              if (powerSuit != null)
                _TrumpChip(suit: powerSuit!)
              else
                Text(
                  'Trump?',
                  style: ArenaText.ui(
                    size: 10.5,
                    weight: FontWeight.w700,
                    color: ArenaColors.goldSoft,
                  ),
                ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'T$trickNumber/13',
                    style: ArenaText.ui(
                      size: 10.5,
                      weight: FontWeight.w800,
                      color: ArenaColors.goldSoft,
                      tabular: true,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: ArenaColors.cream.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: progress,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [ArenaColors.goldDeep, ArenaColors.goldHighlight],
                          ),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              FourTensTracker(myTens: myTens, oppTens: oppTens, compact: true),
              const SizedBox(width: 6),
              _StatusPill(text: statusText, isTie: tensTied, isLead: youLead),
              const Spacer(),
              Flexible(
                child: Text(
                  tiebreakerText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ArenaText.ui(
                    size: 10,
                    weight: FontWeight.w600,
                    color: ArenaColors.creamMuted.withValues(alpha: 0.85),
                    tabular: true,
                  ),
                ),
              ),
            ],
          ),
        ] else ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1) Score + 4 Golden Tens Medallion Tracker
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const _TeamDot(color: ArenaColors.emerald, label: 'You'),
                    const SizedBox(width: 6),
                    Text(
                      '$myTens',
                      style: ArenaText.ui(
                        size: 21,
                        weight: FontWeight.w800,
                        height: 1.0,
                        tabular: true,
                        color: youLead
                            ? ArenaColors.emerald
                            : (oppLeads
                                ? ArenaColors.creamMuted
                                : ArenaColors.cream),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Text(
                        '–',
                        style: ArenaText.ui(
                          size: 16,
                          color: ArenaColors.goldSoft,
                          weight: FontWeight.w800,
                          height: 1.0,
                        ),
                      ),
                    ),
                    Text(
                      '$oppTens',
                      style: ArenaText.ui(
                        size: 21,
                        weight: FontWeight.w800,
                        height: 1.0,
                        tabular: true,
                        color: oppLeads
                            ? ArenaColors.ruby
                            : (youLead
                                ? ArenaColors.creamMuted
                                : ArenaColors.cream),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const _TeamDot(color: ArenaColors.ruby, label: 'Opp'),
                    const SizedBox(width: 10),
                    FourTensTracker(
                      myTens: myTens,
                      oppTens: oppTens,
                      compact: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusPill(text: statusText, isTie: tensTied, isLead: youLead),
              const SizedBox(width: 10),
              const _BarDivider(),
              const SizedBox(width: 10),

              // 2) Trump medallion
              if (powerSuit != null)
                _TrumpChip(suit: powerSuit!)
              else
                Text(
                  'Trump\npending',
                  textAlign: TextAlign.center,
                  style: ArenaText.ui(
                    size: 10,
                    weight: FontWeight.w700,
                    color: ArenaColors.goldSoft.withValues(alpha: 0.78),
                    height: 1.15,
                  ),
                ),
              const SizedBox(width: 10),
              const _BarDivider(),
              const SizedBox(width: 10),

              // 3) Trick progress bar
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Trick $trickNumber of 13',
                    style: ArenaText.ui(
                      size: 11,
                      weight: FontWeight.w800,
                      color: ArenaColors.goldSoft,
                      tabular: true,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    width: 66,
                    height: 5,
                    decoration: BoxDecoration(
                      color: ArenaColors.cream.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    alignment: Alignment.centerLeft,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: progress),
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) => FractionallySizedBox(
                        widthFactor: value,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [ArenaColors.goldDeep, ArenaColors.goldHighlight],
                            ),
                            borderRadius: BorderRadius.circular(3),
                            boxShadow: [
                              BoxShadow(
                                color: ArenaColors.gold.withValues(alpha: 0.45),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 5),
          Container(height: 1, color: ArenaColors.gold.withValues(alpha: 0.12)),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  lastTrickWinnerLabel ??
                      (teammateName != null
                          ? 'You & $teammateName vs $opponentNames'
                          : 'Capture the four 10s'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ArenaText.ui(
                    size: 10.5,
                    weight: FontWeight.w700,
                    color: ArenaColors.champagne,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                tiebreakerText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ArenaText.ui(
                  size: 10.5,
                  weight: FontWeight.w600,
                  color: ArenaColors.creamMuted.withValues(alpha: 0.8),
                  tabular: true,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _TeamDot extends StatelessWidget {
  const _TeamDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 5),
            ],
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: ArenaText.ui(
            size: 10.5,
            weight: FontWeight.w700,
            color: ArenaColors.creamMuted,
            height: 1.0,
          ),
        ),
      ],
    );
  }
}

class _BarDivider extends StatelessWidget {
  const _BarDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: ArenaColors.gold.withValues(alpha: 0.16),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.text,
    required this.isTie,
    this.isLead = false,
  });

  final String text;
  final bool isTie;
  final bool isLead;

  @override
  Widget build(BuildContext context) {
    final bg = isTie
        ? ArenaColors.cream.withValues(alpha: 0.08)
        : isLead
            ? ArenaColors.emerald.withValues(alpha: 0.18)
            : ArenaColors.ruby.withValues(alpha: 0.18);
    final border = isTie
        ? ArenaColors.gold.withValues(alpha: 0.25)
        : isLead
            ? ArenaColors.emerald.withValues(alpha: 0.55)
            : ArenaColors.ruby.withValues(alpha: 0.55);
    final fg = isTie
        ? ArenaColors.creamMuted
        : isLead
            ? ArenaColors.emerald
            : const Color(0xFFFF8F8F);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 1),
      ),
      child: Text(
        text,
        style: ArenaText.ui(size: 10, weight: FontWeight.w800, color: fg),
      ),
    );
  }
}

class _TrumpChip extends StatelessWidget {
  const _TrumpChip({required this.suit});
  final String suit;

  @override
  Widget build(BuildContext context) {
    final lower = suit.toLowerCase();
    final symbol = switch (lower) {
      'hearts' => '♥',
      'diamonds' => '♦',
      'clubs' => '♣',
      _ => '♠',
    };
    final isRed = lower == 'hearts' || lower == 'diamonds';
    final color = isRed ? const Color(0xFFFF6878) : ArenaColors.goldHighlight;
    final label = '${suit[0].toUpperCase()}${suit.substring(1).toLowerCase()}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: ArenaColors.inkSoft.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isRed
              ? ArenaColors.ruby.withValues(alpha: 0.55)
              : ArenaColors.gold.withValues(alpha: 0.50),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.14),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Trump',
            style: ArenaText.ui(
              size: 8.5,
              weight: FontWeight.w700,
              color: ArenaColors.creamMuted.withValues(alpha: 0.75),
              height: 1.0,
            ),
          ),
          const SizedBox(height: 1),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                symbol,
                style: TextStyle(color: color, fontSize: 12.5, height: 1.0),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: ArenaText.ui(
                  size: 11,
                  weight: FontWeight.w800,
                  color: color,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
