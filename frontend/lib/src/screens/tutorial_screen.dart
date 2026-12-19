import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import '../widgets/ambient_motion.dart';
import '../widgets/royal_widgets.dart';

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  final PageController _pageCtrl = PageController();
  int _currentPage = 0;

  static const _steps = [
    _TutorialStep(
      icon: Icons.groups_rounded,
      tag: 'TEAMWORK',
      title: 'WELCOME TO CAPTURE TENS',
      description:
          'A high-speed 4-player 2v2 trick-taking arena where you and your partner across the table battle two opponents.',
      tip: 'Seats 0 + 2 team up vs seats 1 + 3.',
      accent: ArenaColors.emerald,
    ),
    _TutorialStep(
      icon: Icons.workspace_premium_rounded,
      tag: 'OBJECTIVE',
      title: 'CAPTURE ALL FOUR 10S',
      description:
          'Across 13 brisk tricks, the team that secures the most golden 10s wins the table immediately.',
      tip: 'Tiebreakers: total cards captured, then total Aces.',
      accent: ArenaColors.gold,
    ),
    _TutorialStep(
      icon: Icons.flash_on_rounded,
      tag: 'POWER SUIT',
      title: 'DECLARE THE TRUMP SUIT',
      description:
          'After seeing the first 5 cards, the opening player locks in a Trump (Power) suit. Trump cuts beat every other suit.',
      tip: 'Choose the suit where you hold the strongest cards.',
      accent: ArenaColors.goldSoft,
    ),
    _TutorialStep(
      icon: Icons.style_rounded,
      tag: 'CORE RULE',
      title: 'FOLLOW THE LEAD SUIT',
      description:
          'Every trick opens with a led card. If you hold that suit in hand, you must follow it.',
      tip: 'Void in the lead suit? Play anything — including Trump.',
      accent: ArenaColors.emerald,
    ),
    _TutorialStep(
      icon: Icons.arrow_upward_rounded,
      tag: 'ESCALATE',
      title: 'PLAY HIGHER WHEN CHALLENGED',
      description:
          'Following the lead suit means beating the current highest card — unless your partner is already winning.',
      tip: 'Rank order: A > K > Q > J > 10 > 9 > 8 > 7 > 6 > 5 > 4 > 3 > 2.',
      accent: ArenaColors.gold,
    ),
    _TutorialStep(
      icon: Icons.shield_rounded,
      tag: 'STRATEGY',
      title: 'PROTECT YOUR 10S',
      description:
          'You cannot discard an off-suit 10 while holding more than 3 cards in your hand.',
      tip: 'Drop vulnerable 10s only when your partner owns the trick.',
      accent: ArenaColors.goldSoft,
    ),
    _TutorialStep(
      icon: Icons.block_rounded,
      tag: 'OPENING TRICK',
      title: 'TRICK 1 TRUCE',
      description:
          'On the very first trick, no Trump cards and no 10s may be played unless you have zero legal alternatives.',
      tip: 'Keeps the opening clash fair for both squads.',
      accent: ArenaColors.ruby,
    ),
    _TutorialStep(
      icon: Icons.emoji_events_rounded,
      tag: 'DEPLOY',
      title: 'READY FOR THE ARENA',
      description:
          'Sharpen your reads in Bot Combat or queue straight into Ranked 2v2 to climb Season 1.',
      tip: 'Watch the four golden 10 medallions at the top HUD.',
      accent: ArenaColors.gold,
    ),
  ];

  void _next() {
    if (_currentPage < _steps.length - 1) {
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  void _prev() {
    if (_currentPage > 0) {
      _pageCtrl.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('tutorial_completed', true);
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentPage == _steps.length - 1;
    final activeStep = _steps[_currentPage];

    return Scaffold(
      backgroundColor: ArenaColors.ink,
      body: RoyalBackground(
        showDiagonalSplit: true,
        motionIntensity: 0.85,
        child: Stack(
          children: [
            Positioned.fill(
              child: KineticWatermarkTen(
                text: '0${_currentPage + 1}',
                alignment: const Alignment(-0.96, 0.10),
                fontSize: 380,
                angle: -0.14,
                color: activeStep.accent,
                opacity: 0.06,
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    children: [
                      // Top briefing bar
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 12, 0),
                        child: Row(
                          children: [
                            Text(
                              'HOW TO PLAY  ·  ${_currentPage + 1}/${_steps.length}',
                              style: ArenaText.display(
                                size: 17,
                                weight: FontWeight.w900,
                                letterSpacing: 1.2,
                                color: ArenaColors.goldSoft,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            const Spacer(),
                            if (!isLast)
                              TextButton(
                                onPressed: _finish,
                                child: Text(
                                  'SKIP',
                                  style: ArenaText.ui(
                                    color: ArenaColors.creamMuted,
                                    size: 12,
                                    weight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: PageView.builder(
                          controller: _pageCtrl,
                          onPageChanged: (i) => setState(() => _currentPage = i),
                          itemCount: _steps.length,
                          itemBuilder: (context, index) {
                            final step = _steps[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              child: Center(
                                child: RoyalPanel(
                                  borderRadius: 16,
                                  accentColor: step.accent,
                                  padding: const EdgeInsets.fromLTRB(26, 30, 26, 26),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Transform(
                                        transform: Matrix4.skewX(-0.2),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 11, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: step.accent.withValues(alpha: 0.16),
                                            border: Border.all(
                                              color: step.accent.withValues(alpha: 0.8),
                                            ),
                                          ),
                                          child: Transform(
                                            transform: Matrix4.skewX(0.2),
                                            child: Text(
                                              'STEP 0${index + 1} · ${step.tag}',
                                              style: ArenaText.ui(
                                                size: 10,
                                                weight: FontWeight.w800,
                                                letterSpacing: 1.0,
                                                color: step.accent,
                                                height: 1.0,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                      Container(
                                        width: 82,
                                        height: 82,
                                        decoration: ShapeDecoration(
                                          color: step.accent.withValues(alpha: 0.14),
                                          shape: BeveledRectangleBorder(
                                            borderRadius: BorderRadius.circular(16),
                                            side: BorderSide(
                                              color: step.accent,
                                              width: 1.8,
                                            ),
                                          ),
                                          shadows: [
                                            BoxShadow(
                                              color: step.accent.withValues(alpha: 0.36),
                                              blurRadius: 26,
                                            ),
                                          ],
                                        ),
                                        alignment: Alignment.center,
                                        child: Icon(
                                          step.icon,
                                          size: 40,
                                          color: step.accent,
                                        ),
                                      ),
                                      const SizedBox(height: 22),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 6),
                                        child: Text(
                                          step.title,
                                          style: ArenaText.display(
                                            color: ArenaColors.cream,
                                            size: 28,
                                            weight: FontWeight.w900,
                                            letterSpacing: 1.0,
                                            fontStyle: FontStyle.italic,
                                            height: 0.98,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        step.description,
                                        style: ArenaText.ui(
                                          color: ArenaColors.cream.withValues(alpha: 0.86),
                                          size: 14.5,
                                          weight: FontWeight.w500,
                                          height: 1.5,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 20),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 11,
                                        ),
                                        decoration: BoxDecoration(
                                          color: step.accent.withValues(alpha: 0.10),
                                          border: Border(
                                            left: BorderSide(
                                              color: step.accent,
                                              width: 3,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.bolt_rounded,
                                              color: step.accent,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                step.tip,
                                                style: ArenaText.ui(
                                                  color: ArenaColors.cream,
                                                  size: 12.5,
                                                  weight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        child: Column(
                          children: [
                            // Skewed esports step progress segments
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(_steps.length, (i) {
                                final active = _currentPage == i;
                                final done = i < _currentPage;
                                return Transform(
                                  transform: Matrix4.skewX(-0.28),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 240),
                                    margin: const EdgeInsets.symmetric(horizontal: 3),
                                    width: active ? 28 : 12,
                                    height: 6,
                                    color: active
                                        ? activeStep.accent
                                        : done
                                            ? ArenaColors.gold.withValues(alpha: 0.65)
                                            : ArenaColors.cream.withValues(alpha: 0.16),
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                if (_currentPage > 0) ...[
                                  Expanded(
                                    flex: 2,
                                    child: RoyalGoldButton(
                                      label: 'Back',
                                      icon: Icons.arrow_back_rounded,
                                      primary: false,
                                      height: 50,
                                      onTap: _prev,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                ],
                                Expanded(
                                  flex: 3,
                                  child: RoyalGoldButton(
                                    label: isLast ? 'Start Playing' : 'Next',
                                    icon: isLast
                                        ? Icons.play_arrow_rounded
                                        : Icons.arrow_forward_rounded,
                                    height: 50,
                                    onTap: _next,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TutorialStep {
  const _TutorialStep({
    required this.icon,
    required this.tag,
    required this.title,
    required this.description,
    required this.tip,
    required this.accent,
  });

  final IconData icon;
  final String tag;
  final String title;
  final String description;
  final String tip;
  final Color accent;
}
