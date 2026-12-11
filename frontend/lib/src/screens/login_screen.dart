import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart' show GoogleSwitchResult;
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/arena_loading.dart';
import '../widgets/hero_card_fan.dart';
import '../widgets/royal_widgets.dart';
import '../widgets/google_sign_in_web_button_stub.dart'
    if (dart.library.html) '../widgets/google_sign_in_web_button.dart' as google_web;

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
    _fadeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000))..repeat(reverse: true);

    _fadeCtrl.forward();
    Future.delayed(const Duration(milliseconds: 600), () {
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Session expired. Please sign in again.'), backgroundColor: Colors.redAccent));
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

  /// PR-A (G3): forget the cached Google account and re-render the GIS
  /// button, so the player can pick a different Google account instead of
  /// being silently signed into the one the browser last picked.
  ///
  /// Round 3: the tap is acknowledged at once ("Signing out of Google…")
  /// and the whole switch is bounded — sign-out is capped at 5s per call
  /// and the chooser prompt at 15s — so the link can never look dead for
  /// a minute again (Round 2's 60s silent wait failed live on 3 taps).
  /// The outcome is always said in plain words: an account means the
  /// confirm dialog follows; suppressed means tap the Google button;
  /// timed out means reload the page — a hung prompt wedges the plugin's
  /// method queue until reload, so no later Google call can succeed.
  /// Never signs out on mount. A repeat tap while a switch is running is
  /// ignored.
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
      result = await app.auth.switchGoogleAccount();
    } finally {
      if (mounted) setState(() => _switchingGoogle = false);
    }
    if (!mounted) return;
    setState(() => _googleButtonKey++);
    switch (result) {
      case GoogleSwitchResult.picked:
        // The confirm dialog follows via the credential stream; hide the
        // "Signing out…" note so it does not sit behind the dialog.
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

  /// Shows the "waking up the server" hint after ~6s of waiting. Shared by
  /// the guest and Google paths (PR-A G6): the Render free tier can take
  /// ~25-30s to wake for either one.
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
        // New accounts need a username before entering the lobby.
        if (app.hasChosenUsername != true) {
          Navigator.pushReplacementNamed(context, '/choose-username');
        } else {
          Navigator.pushReplacementNamed(context, '/lobby');
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Login failed: $e'), backgroundColor: Colors.redAccent));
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
              backgroundColor: Colors.redAccent,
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

    final reduced = MediaQuery.disableAnimationsOf(context);
    final form = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(hasCached ? 'Welcome back.' : 'Take your seat.',
              style: const TextStyle(fontFamily: 'ArenaDisplay', fontSize: 44, height: 1, color: ArenaColors.cream)),
            const SizedBox(height: 12),
            const Text('Find your partner. Capture the tens. Win the table.',
              style: TextStyle(fontSize: 16, color: Color(0xFFC5CED8), height: 1.5)),
            const SizedBox(height: 32),
            _buildButtons(hasCached, app),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () => Navigator.pushNamed(context, '/tutorial'),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Learn how to play'),
            ),
            const SizedBox(height: 24),
            const Text('Four players · Two teams · One table',
              style: TextStyle(color: Color(0xFFB4BFCC), fontSize: 13)),
          ],
        ),
      ),
    );
    Widget cover(bool wide) => ClipRRect(
      borderRadius: BorderRadius.circular(wide ? 24 : 16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/tournament_cover.jpg', fit: BoxFit.cover,
            alignment: Alignment.center, errorBuilder: (_, __, ___) => const ColoredBox(color: ArenaColors.panel)),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0x00090E17), Color(0x22090E17), Color(0xEE090E17)]))),
          Positioned(left: 24, right: 24, bottom: 22,
            child: Text('Capture Tens\nArena', style: TextStyle(
              fontFamily: 'ArenaDisplay', fontSize: wide ? 64 : 38, height: .85,
              color: ArenaColors.cream))),
        ],
      ),
    );
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: ArenaColors.ink)),
          SafeArea(
            child: LayoutBuilder(builder: (context, constraints) {
              final wide = constraints.maxWidth >= 780;
              final content = Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1280),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(wide ? 28 : 14),
                    child: wide
                      ? Row(children: [
                          Expanded(flex: 6, child: SizedBox(height: (constraints.maxHeight - 56).clamp(440.0, 780.0).toDouble(), child: cover(true))),
                          Expanded(flex: 5, child: Center(child: form)),
                        ])
                      : Column(children: [
                          SizedBox(height: 250, width: double.infinity, child: cover(false)),
                          const SizedBox(height: 12),
                          form,
                        ]),
                  ),
                ),
              );
              return reduced ? content : FadeTransition(opacity: _fadeCtrl, child: content);
            }),
          ),
          if (_loading) Positioned.fill(child: ArenaLoading(
            message: 'Connecting to the Arena…',
            subMessage: _showSlowHint
              ? 'The server is waking up. Please wait; no need to tap again.'
              : 'Signing you in…',
          )),
        ],
      ),
    );
  }

  Widget _buildHeroEmblem() {
    return AnimatedBuilder(
      animation: _pulseCtrl,
      builder: (context, _) {
        final p = Curves.easeInOut.transform(_pulseCtrl.value);
        return Transform.scale(
          scale: 1.0 + 0.025 * p,
          child: Container(
            width: 190,
            height: 190,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Color.lerp(
                  const Color(0xFFB38D59),
                  const Color(0xFFFFE9A8),
                  p,
                )!.withOpacity(0.85),
                width: 2.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFF4D9A7).withOpacity(0.32 + 0.18 * p),
                  blurRadius: 30 + 16 * p,
                  spreadRadius: 2 + 3 * p,
                ),
                const BoxShadow(
                  color: Color(0xFF203E4C),
                  blurRadius: 40,
                  spreadRadius: 8,
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.75),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/capture_tens_hero_emblem.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => HeroCardFan(pulse: _pulseCtrl),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.15 + 0.10 * p),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSuitStrip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.25),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: ArenaColors.gold.withOpacity(0.25),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _SuitIcon('♠', const Color(0xFFE2E8F0)),
          _diamondDot(),
          _SuitIcon('♥', const Color(0xFFEF4444)),
          _diamondDot(),
          _SuitIcon('♣', const Color(0xFFE2E8F0)),
          _diamondDot(),
          _SuitIcon('♦', const Color(0xFFEF4444)),
        ],
      ),
    );
  }

  Widget _diamondDot() => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 10),
    child: Text('♦', style: TextStyle(fontSize: 8, color: Color(0x66FFD166))),
  );

  Widget _SuitIcon(String s, Color c) => Text(
    s,
    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: c.withOpacity(0.85)),
  );

  /// Plain-words version of a Google sign-in failure. The raw SDK
  /// errors ("Bad state: Future already completed") mean nothing to a
  /// player, and a stale one used to sit on screen as a red banner
  /// even for guest play. A failed sign-in must never block guest play.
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
    // PR-A (G4): backend failures, told apart by status / machine code.
    // The backend returns a `code` (token_expired / invalid_audience /
    // invalid_token) with its 401s, and the message carries the status.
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
    // Round 3: the GIS prompt was suppressed or dismissed (FedCM
    // cooldown, or no Google session in the browser) — the rendered GIS
    // button's popup flow is offered instead, so point the player at it.
    if (msg.contains('prompt suppressed')) {
      return "Tap the official Google button below to sign in, or play as guest.";
    }
    // Round 2, bug 2: the Google popup closed without a credential
    // (e.g. Google's Error 400 page). The plugin never reports the
    // underlying error, so this is the only signal the attempt failed.
    if (msg.contains('did not complete')) {
      return "Google sign-in didn't work — try again or play as a guest.";
    }
    return 'Google sign-in did not work. You can still play as a guest.';
  }

  Widget _buildGoogleButton(AppState app, {bool compact = false}) {
    if (kIsWeb) {
      return google_web.GoogleSignInWebButton(
        // Remounted after "Use a different Google account" so the GIS
        // button renders fresh (PR-A G3).
        key: ValueKey('google-$_googleButtonKey'),
        googleSignIn: app.auth.googleSignIn,
        compact: compact,
        // Round 3: one handler for both the dialog's switch button and
        // the standalone link — it signs out, re-offers the chooser and
        // says the outcome in plain words.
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
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(_friendlyGoogleError(error)),
                backgroundColor: Colors.redAccent,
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

  /// PR-A (G3): lets the player pick a different Google account than the
  /// one the browser would otherwise auto-select. Signs the cached Google
  /// account out and re-renders the GIS button; never signs out on mount.
  Widget _buildSwitchGoogleAccountButton() {
    return TextButton(
      onPressed: _switchingGoogle ? null : _switchGoogleAccount,
      style: TextButton.styleFrom(
        foregroundColor: ArenaColors.goldSoft.withOpacity(0.85),
      ),
      child: const Text(
        'Use a different Google account',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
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
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                  color: ArenaColors.ink,
                ),
                children: [
                  const TextSpan(text: 'Continue as  '),
                  TextSpan(
                    text: app.cachedUsername,
                    style: const TextStyle(fontWeight: FontWeight.w900),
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
        RoyalGoldButton(label: 'New Guest', icon: Icons.person_add_rounded,
          loading: false, onTap: _loginAsGuest, primary: false, height: 48),
        const SizedBox(height: 10),
        _buildGoogleButton(app),
        const SizedBox(height: 8),
        _buildSwitchGoogleAccountButton(),
      ]);
    }
    return Column(children: [
      // Primary radiant gold Guest CTA button
      GlowPulse(
        child: RoyalGoldButton(
          label: 'Play as Guest',
          icon: Icons.play_arrow_rounded,
          loading: _loading,
          onTap: _loginAsGuest,
          primary: true,
        ),
      ),
      const SizedBox(height: 14),
      // Elegant Divider
      Row(
        children: [
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, Colors.white.withOpacity(0.18)],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'OR SIGN IN WITH',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                color: Colors.white.withOpacity(0.40),
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.white.withOpacity(0.18), Colors.transparent],
                ),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      _buildGoogleButton(app),
      const SizedBox(height: 6),
      _buildSwitchGoogleAccountButton(),
    ]);
  }
}
