import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart' show GoogleSwitchResult;
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/ambient_motion.dart';
import '../widgets/arena_loading.dart';
import '../widgets/hero_card_fan.dart';
import '../widgets/royal_widgets.dart';
import '../widgets/google_sign_in_web_button_stub.dart'
    if (dart.library.js_interop) '../widgets/google_sign_in_web_button.dart' as google_web;

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  late final AnimationController _fadeCtrl;
  late final AnimationController _pulseCtrl;
  bool _loading = false;
  /// Shown after ~6s of waiting: the Render free tier can take ~25-30s
  /// to wake, and a bare "Connecting…" gives the player no explanation.
  bool _showSlowHint = false;
  bool _buttonsVisible = false;
  // Bumped after "Use a different Google account" so the GIS button is
  // rendered fresh (PR-A G3).
  int _googleButtonKey = 0;
  double _mouseX = 0.0;
  double _mouseY = 0.0;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 580));
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat(reverse: true);

    _fadeCtrl.forward();
    Future.delayed(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _buttonsVisible = true);
    });
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _continueAsExisting() async {
    setState(() => _loading = true);
    final app = context.read<AppState>();
    try {
      await app.continueAsExisting();
      if (mounted) {
        if (app.hasChosenUsername != true) {
          Navigator.pushReplacementNamed(context, '/choose-username');
        } else {
          Navigator.pushReplacementNamed(context, '/lobby');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Session expired. Please sign in again.'),
            backgroundColor: ArenaColors.danger,
          ),
        );
        await app.auth.clearSession();
        app.cachedUsername = null;
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _showSlowHint = false;
        });
      }
    }
  }

  bool _switchingGoogle = false;

  Future<void> _switchGoogleAccount() async {
    if (_switchingGoogle) return;
    setState(() => _switchingGoogle = true);
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Signing out of Google…'),
          duration: Duration(seconds: 15),
        ),
      );
    final app = context.read<AppState>();
    GoogleSwitchResult result;
    try {
      result = await app.auth.switchGoogleAccount(promptChooser: !kIsWeb);
    } finally {
      if (mounted) setState(() => _switchingGoogle = false);
    }
    if (!mounted) return;
    setState(() => _googleButtonKey++);
    switch (result) {
      case GoogleSwitchResult.picked:
        messenger.hideCurrentSnackBar();
      case GoogleSwitchResult.suppressed:
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Signed out of Google — tap "Sign in with Google" and pick an account.',
              ),
              duration: Duration(seconds: 4),
            ),
          );
      case GoogleSwitchResult.timedOut:
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                "Signed out of Google, but the chooser didn't open. Reload the page and try again, or play as a guest.",
              ),
              duration: Duration(seconds: 6),
            ),
          );
    }
  }

  void _startSlowHintTimer() {
    Future.delayed(const Duration(seconds: 6), () {
      if (mounted && _loading) setState(() => _showSlowHint = true);
    });
  }

  Future<void> _loginAsGuest() async {
    setState(() {
      _loading = true;
      _showSlowHint = false;
    });
    _startSlowHintTimer();
    final app = context.read<AppState>();
    try {
      await app.bootGuest();
      if (mounted) {
        if (app.hasChosenUsername != true) {
          Navigator.pushReplacementNamed(context, '/choose-username');
        } else {
          Navigator.pushReplacementNamed(context, '/lobby');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Login failed: $e'),
            backgroundColor: ArenaColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _showSlowHint = false;
        });
      }
    }
  }

  Future<void> _loginWithGoogle() async {
    setState(() {
      _loading = true;
      _showSlowHint = false;
    });
    _startSlowHintTimer();
    final app = context.read<AppState>();
    try {
      await app.loginWithGoogle();
      if (mounted) {
        if (app.hasChosenUsername != true) {
          Navigator.pushReplacementNamed(context, '/choose-username');
        } else {
          Navigator.pushReplacementNamed(context, '/lobby');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(_friendlyGoogleError(e)),
              backgroundColor: ArenaColors.danger,
              duration: const Duration(seconds: 4),
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _showSlowHint = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final hasCached = app.hasCachedSession;

    return Scaffold(
      backgroundColor: ArenaColors.ink,
      body: MouseRegion(
        onHover: (event) {
          final size = MediaQuery.of(context).size;
          if (size.width > 0 && size.height > 0) {
            setState(() {
              _mouseX = ((event.position.dx / size.width) * 2 - 1).clamp(-1.0, 1.0);
              _mouseY = ((event.position.dy / size.height) * 2 - 1).clamp(-1.0, 1.0);
            });
          }
        },
        onExit: (_) {
          setState(() {
            _mouseX = 0.0;
            _mouseY = 0.0;
          });
        },
        child: Stack(
          children: [
            // Full-bleed diagonal split-screen esports battle backdrop
            Positioned.fill(
              child: RoyalBackground(
                backdropAsset: ArenaAssets.loadingBackdrop,
                showDiagonalSplit: true,
                motionIntensity: 1.05,
                showLightRays: true,
                mouseParallax: Offset(_mouseX, _mouseY),
                child: const SizedBox.shrink(),
              ),
            ),
            // Oversized bleeding kinetic `10` graphic watermark behind hero
            const Positioned.fill(
              child: KineticWatermarkTen(
                text: '10',
                alignment: Alignment(-0.98, 0.15),
                fontSize: 430,
                angle: -0.14,
                color: ArenaColors.gold,
                opacity: 0.075,
              ),
            ),
            const Positioned.fill(
              child: KineticWatermarkTen(
                text: '2V2',
                alignment: Alignment(1.06, -0.82),
                fontSize: 210,
                angle: -0.10,
                color: ArenaColors.emerald,
                opacity: 0.055,
              ),
            ),
            // Main responsive asymmetric content
            Positioned.fill(
              child: RepaintBoundary(
                child: TweenAnimationBuilder<Offset>(
                  tween: Tween<Offset>(
                    begin: Offset.zero,
                    end: Offset(_mouseX * 6, _mouseY * 4),
                  ),
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  builder: (context, offset, child) => Transform.translate(
                    offset: offset,
                    child: child,
                  ),
                  child: SafeArea(
                    child: FadeTransition(
                      opacity: CurvedAnimation(
                        parent: _fadeCtrl,
                        curve: Curves.easeOut,
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final isWide = constraints.maxWidth >= 780;
                          final isShort = constraints.maxHeight < 740;

                          final brandWing = Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: isWide
                                ? CrossAxisAlignment.start
                                : CrossAxisAlignment.center,
                            children: [
                              // Skewed LIVE season badge
                              Transform(
                                transform: Matrix4.skewX(-0.22),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: ArenaColors.gold
                                        .withValues(alpha: 0.16),
                                    border: Border.all(
                                      color: ArenaColors.gold
                                          .withValues(alpha: 0.85),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Transform(
                                    transform: Matrix4.skewX(0.22),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 7,
                                          height: 7,
                                          color: ArenaColors.emerald,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'SEASON 1 · 2V2 TRICK-TAKING ARENA',
                                          style: ArenaText.ui(
                                            size: 10.5,
                                            weight: FontWeight.w700,
                                            letterSpacing: 1.1,
                                            color: ArenaColors.goldHighlight,
                                            height: 1.0,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: isShort ? 10 : 14),
                              // Massive italic condensed esports headline
                              isWide
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        ShaderMask(
                                          shaderCallback: (bounds) =>
                                              ArenaColors.goldGradient
                                                  .createShader(bounds),
                                          child: Text(
                                            'CAPTURE\nTENS ARENA ',
                                            style: ArenaText.display(
                                              size: isShort ? 50 : 62,
                                              weight: FontWeight.w900,
                                              color: Colors.white,
                                              height: 0.88,
                                              letterSpacing: 1.6,
                                              fontStyle: FontStyle.italic,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Transform(
                                              transform: Matrix4.skewX(-0.35),
                                              child: Container(
                                                width: 58,
                                                height: 4,
                                                color: ArenaColors.gold,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Transform(
                                              transform: Matrix4.skewX(-0.35),
                                              child: Container(
                                                width: 22,
                                                height: 4,
                                                color: ArenaColors.emerald,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Transform(
                                              transform: Matrix4.skewX(-0.35),
                                              child: Container(
                                                width: 10,
                                                height: 4,
                                                color: ArenaColors.ruby,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    )
                                  : RoyalTitle(
                                      'Capture Tens Arena',
                                      fontSize: isShort ? 34 : 40,
                                      letterSpacing: 1.4,
                                      subtitle:
                                          'Capture all four tens · 13 fast tricks',
                                    ),
                              SizedBox(height: isShort ? 10 : 14),
                              // Skewed 4-Tens hunter tags
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                alignment: isWide
                                    ? WrapAlignment.start
                                    : WrapAlignment.center,
                                children: const [
                                  _HunterTag(suit: '♠', accent: ArenaColors.gold),
                                  _HunterTag(suit: '♥', accent: ArenaColors.ruby),
                                  _HunterTag(suit: '♦', accent: ArenaColors.ruby),
                                  _HunterTag(suit: '♣', accent: ArenaColors.emerald),
                                ],
                              ),
                              SizedBox(height: isShort ? 6 : 12),
                              // Oversized hero card fan breaking toward the diagonal seam
                              Center(
                                child: SizedBox(
                                  width: isWide ? 400 : (isShort ? 265 : 310),
                                  child: HeroCardFan(pulse: _pulseCtrl),
                                ),
                              ),
                            ],
                          );

                          final authDeck = AnimatedOpacity(
                            opacity: _buttonsVisible ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 560),
                            child: AnimatedSlide(
                              offset: _buttonsVisible
                                  ? Offset.zero
                                  : const Offset(0, 0.12),
                              duration: const Duration(milliseconds: 560),
                              curve: Curves.easeOutCubic,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 400),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    RoyalPanel(
                                      borderRadius: 14,
                                      accentColor: ArenaColors.gold,
                                      padding: EdgeInsets.fromLTRB(
                                          24, isWide ? 24 : 18, 24, isWide ? 18 : 14),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          VelvetCrest(
                                            size: isWide ? 82 : 66,
                                            borderRadius: 12,
                                            pulse: _pulseCtrl,
                                          ),
                                          const SizedBox(height: 14),
                                          ShaderMask(
                                            shaderCallback: (bounds) =>
                                                ArenaColors.goldGradient
                                                    .createShader(bounds),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 10),
                                              child: Text(
                                                (hasCached
                                                        ? 'Welcome Back'
                                                        : 'Enter the Arena')
                                                    .toUpperCase(),
                                                textAlign: TextAlign.center,
                                                style: ArenaText.display(
                                                  size: 28,
                                                  weight: FontWeight.w900,
                                                  letterSpacing: 1.4,
                                                  color: Colors.white,
                                                  fontStyle: FontStyle.italic,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '4-player 2v2 · 13 fast tricks · zero downtime',
                                            textAlign: TextAlign.center,
                                            style: ArenaText.ui(
                                              size: 12.5,
                                              color: ArenaColors.creamMuted,
                                              weight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 20),
                                          _buildButtons(hasCached, app),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        TextButton.icon(
                                          onPressed: () => Navigator.pushNamed(
                                              context, '/tutorial'),
                                          icon: const Icon(
                                            Icons.menu_book_rounded,
                                            size: 16,
                                            color: ArenaColors.emerald,
                                          ),
                                          label: Padding(
                                            padding: const EdgeInsets.only(right: 4),
                                            child: Text(
                                              'HOW TO PLAY',
                                              style: ArenaText.display(
                                                color: ArenaColors.emerald,
                                                weight: FontWeight.w800,
                                                size: 15,
                                                letterSpacing: 1.0,
                                                fontStyle: FontStyle.italic,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Container(
                                          width: 1,
                                          height: 14,
                                          margin: const EdgeInsets.symmetric(
                                              horizontal: 10),
                                          color: ArenaColors.cream
                                              .withValues(alpha: 0.2),
                                        ),
                                        Text(
                                          'V1.0',
                                          style: ArenaText.ui(
                                            size: 11,
                                            color: ArenaColors.creamMuted
                                                .withValues(alpha: 0.55),
                                            weight: FontWeight.w700,
                                            letterSpacing: 1.2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );

                          return SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 16,
                            ),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: (constraints.maxHeight - 32)
                                    .clamp(0.0, double.infinity),
                              ),
                              child: Center(
                                child: isWide
                                    ? ConstrainedBox(
                                        constraints: const BoxConstraints(
                                            maxWidth: 1080),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Expanded(
                                              flex: 11,
                                              child: brandWing,
                                            ),
                                            const SizedBox(width: 36),
                                            Flexible(
                                              flex: 9,
                                              child: Center(child: authDeck),
                                            ),
                                          ],
                                        ),
                                      )
                                    : ConstrainedBox(
                                        constraints: const BoxConstraints(
                                            maxWidth: 420),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            brandWing,
                                            SizedBox(height: isShort ? 8 : 12),
                                            authDeck,
                                          ],
                                        ),
                                      ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),

            if (_loading)
              Positioned.fill(
                child: ArenaLoading(
                  message: 'Connecting to the Arena…',
                  subMessage: _showSlowHint
                      ? 'Waking up the server — this can take about 30 seconds on the free tier. Please wait, no need to tap again.'
                      : 'Signing you in…',
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _friendlyGoogleError(Object e) {
    final msg = e.toString();
    if (msg.contains('Future already completed') || msg.contains('Bad state')) {
      return 'Google sign-in is busy right now. Please tap again.';
    }
    if (msg.contains('popup_closed') || msg.contains('cancelled')) {
      return 'Google sign-in was cancelled. You can still play as a guest.';
    }
    if (msg.contains('network') || msg.contains('Failed to fetch')) {
      return 'Could not reach Google. Check your connection and try again.';
    }
    if (msg.contains('500') || msg.contains('not configured')) {
      return "Google login isn't set up on the server yet — please play as a guest.";
    }
    if (msg.contains('401') ||
        msg.contains('token_expired') ||
        msg.contains('invalid_audience') ||
        msg.contains('invalid_token')) {
      return "Google couldn't verify that account — try a different Google account.";
    }
    if (msg.contains('TimeoutException')) {
      return 'The server is waking up — try again in a few seconds.';
    }
    if (msg.contains('prompt suppressed')) {
      return 'Tap the official Google button below to sign in, or play as guest.';
    }
    if (msg.contains('did not complete')) {
      return "Google sign-in didn't work — try again or play as a guest.";
    }
    return 'Google sign-in did not work. You can still play as a guest.';
  }

  Widget _buildGoogleButton(AppState app, {bool compact = false}) {
    if (kIsWeb) {
      return google_web.GoogleSignInWebButton(
        key: ValueKey('google-$_googleButtonKey'),
        googleSignIn: app.auth.googleSignIn,
        compact: compact,
        preferOfficialButton: true,
        onSwitchAccount: _switchGoogleAccount,
        onIdToken: (idToken, username) async {
          setState(() {
            _loading = true;
            _showSlowHint = false;
          });
          _startSlowHintTimer();
          try {
            await app.loginWithGoogleIdToken(idToken, username: username);
            if (mounted) {
              if (app.hasChosenUsername != true) {
                Navigator.pushReplacementNamed(context, '/choose-username');
              } else {
                Navigator.pushReplacementNamed(context, '/lobby');
              }
            }
          } finally {
            if (mounted) {
              setState(() {
                _loading = false;
                _showSlowHint = false;
              });
            }
          }
        },
        onError: (error) {
          if (!mounted) return;
          final isHint = error.toString().contains('prompt suppressed');
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(_friendlyGoogleError(error)),
                backgroundColor: isHint ? ArenaColors.panelElevated : ArenaColors.danger,
                duration: const Duration(seconds: 4),
              ),
            );
        },
      );
    }

    return RoyalGoldButton(
      label: compact ? 'Google' : 'Sign in with Google',
      icon: Icons.g_mobiledata,
      loading: _loading,
      onTap: _loginWithGoogle,
      primary: false,
    );
  }

  Widget _buildSwitchGoogleAccountButton() {
    return TextButton(
      onPressed: _switchingGoogle ? null : _switchGoogleAccount,
      style: TextButton.styleFrom(
        foregroundColor: ArenaColors.goldSoft.withValues(alpha: 0.88),
      ),
      child: Text(
        'Use a different Google account',
        style: ArenaText.ui(
          size: 12,
          weight: FontWeight.w600,
          color: ArenaColors.goldSoft.withValues(alpha: 0.88),
        ),
      ),
    );
  }

  Widget _buildButtons(bool hasCached, AppState app) {
    if (hasCached) {
      return Column(children: [
        GlowPulse(
          child: RoyalGoldButton(
            label: 'Continue as ${app.cachedUsername}',
            labelWidget: RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                style: ArenaText.display(
                  size: 18,
                  weight: FontWeight.w900,
                  letterSpacing: 1.0,
                  color: ArenaColors.ink,
                  fontStyle: FontStyle.italic,
                ),
                children: [
                  const TextSpan(text: 'CONTINUE AS  '),
                  TextSpan(
                    text: (app.cachedUsername ?? '').toUpperCase(),
                  ),
                ],
              ),
            ),
            icon: Icons.arrow_forward_rounded,
            loading: _loading,
            onTap: _continueAsExisting,
            primary: true,
          ),
        ),
        const SizedBox(height: 12),
        RoyalGoldButton(
          label: 'New Guest',
          icon: Icons.person_add_rounded,
          loading: false,
          onTap: _loginAsGuest,
          primary: false,
          height: 46,
        ),
        const SizedBox(height: 10),
        _buildGoogleButton(app, compact: false),
        const SizedBox(height: 6),
        _buildSwitchGoogleAccountButton(),
      ]);
    }
    return Column(children: [
      GlowPulse(
        child: RoyalGoldButton(
          label: 'Play as Guest',
          icon: Icons.play_arrow_rounded,
          loading: _loading,
          onTap: _loginAsGuest,
          primary: true,
        ),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    ArenaColors.emerald.withValues(alpha: 0.45),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'OR SIGN IN WITH',
              style: ArenaText.ui(
                size: 10,
                weight: FontWeight.w700,
                letterSpacing: 1.4,
                color: ArenaColors.creamMuted.withValues(alpha: 0.72),
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    ArenaColors.gold.withValues(alpha: 0.45),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      _buildGoogleButton(app),
      const SizedBox(height: 6),
      _buildSwitchGoogleAccountButton(),
    ]);
  }
}

class _HunterTag extends StatelessWidget {
  const _HunterTag({required this.suit, required this.accent});
  final String suit;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Transform(
      transform: Matrix4.skewX(-0.22),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: ArenaColors.panel.withValues(alpha: 0.85),
          border: Border.all(
            color: accent.withValues(alpha: 0.72),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.22),
              blurRadius: 10,
            ),
          ],
        ),
        child: Transform(
          transform: Matrix4.skewX(0.22),
          child: Text(
            '10$suit',
            style: ArenaText.display(
              size: 15,
              weight: FontWeight.w900,
              color: accent,
              letterSpacing: 0.4,
              height: 1.0,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ),
    );
  }
}
