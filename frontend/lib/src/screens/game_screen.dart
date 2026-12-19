import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/arena_card.dart';
import '../models/match_state.dart';
import '../services/audio_service.dart';
import '../state/app_state.dart';
import '../widgets/arena_card_widget.dart';
import '../widgets/arena_fx.dart';
import '../widgets/captures_bar.dart';
import '../widgets/deal_animation.dart';
import '../widgets/emote_picker.dart';
import '../widgets/game_table.dart';
import '../widgets/match_result_overlay.dart';
import '../theme.dart';
import '../widgets/power_suit_picker.dart';
import '../widgets/rotate_landscape_hint.dart';
import '../widgets/royal_widgets.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  bool _showDealAnimation = true;
  String? _trickWinnerMessage;
  /// Persistent "Last trick: <name> · Team A" — never auto-cleared,
  /// unlike the 2.2s transient [_trickWinnerMessage] banner.
  String? _lastTrickLabel;
  String? _lastPowerSuit;
  int _lastTrickCount = 0;
  int _prevMyTens = 0;
  int _prevOppTens = 0;
  int _shakeTrigger = 0;
  String? _burstLabel;
  String? _burstSublabel;
  Color _burstColor = ArenaColors.gold;
  bool _burstIsTen = false;
  int _burstSeq = 0;
  String? _trumpStampSuit;
  String _trumpStampBy = '';
  bool _waitTimedOut = false;
  int _waitSeconds = 0;
  String? _lastMatchDifficulty;
  /// Set the moment the player taps Home / Play Again on the victory
  /// modal. The overlay unmounts immediately, so the buttons can never
  /// look dead — even if navigation or a late server broadcast is slow,
  /// the player sees the result go away at once. Reset when a new match
  /// id arrives (see build, below).
  bool _resultDismissed = false;
  /// Guard: the quit dialog must never open twice. Two stacked
  /// identical dialogs made the first tap look dead in the Round 5
  /// test — it only popped the top copy.
  bool _quitDialogOpen = false;
  String? _lastMatchId;

  // Preferences
  bool _highlightLegal = true;
  bool _autoSortHand = true;
  bool _tableTilt3d = false;
  bool _rotateHintDismissed = false;
  bool _forceShowRotateHint = false;

  void _toggleOrientationHint(bool currentlyLandscape) {
    try {
      SystemChrome.setPreferredOrientations(
        currentlyLandscape
            ? const [DeviceOrientation.portraitUp]
            : const [
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
                DeviceOrientation.portraitUp,
              ],
      );
    } catch (_) {}
    if (!currentlyLandscape) {
      setState(() {
        _forceShowRotateHint = true;
        _rotateHintDismissed = false;
      });
    }
  }

  // HUD Banner Alert (Top notification - never covers the cards!)
  String? _bannerAlert;
  /// True when the banner is a sticky illegal-tap hint: it stays until
  /// the player's turn starts (or they play a legal card), instead of
  /// auto-clearing after 3s.
  bool _bannerSticky = false;
  /// When the current banner was shown — a sticky hint must stay
  /// readable for at least 1.5s (see the turn-change clear in build).
  DateTime? _bannerShownAt;
  /// Turn state on the previous build — a sticky hint clears only when
  /// the turn CHANGES to the player, not on every build during their
  /// own turn (an illegal tap on their own turn, e.g. wrong suit, must
  /// keep its hint visible until they play a legal card).
  bool _wasMyTurn = false;
  IconData? _bannerIcon;
  Color? _bannerColor;

  @override
  void initState() {
    super.initState();
    AudioService.instance.playGameBgm();
    _loadPreferences();
    _startWaitTimer();
    // Starting a match must be an explicit action from the lobby/retry button.
    // Auto-starting here made a remounted GameScreen launch another bot match
    // after the user had intentionally left the previous match.
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _highlightLegal = prefs.getBool('pref_highlight_legal') ?? true;
      _autoSortHand = prefs.getBool('pref_auto_sort_hand') ?? true;
      _tableTilt3d = prefs.getBool('pref_table_tilt_3d') ?? false;
    });
  }

  void _showBannerAlert(String message, IconData icon, Color color,
      {bool sticky = false}) {
    if (!mounted) return;
    setState(() {
      _bannerAlert = message;
      _bannerIcon = icon;
      _bannerColor = color;
      _bannerSticky = sticky;
      _bannerShownAt = DateTime.now();
    });
    if (sticky) return; // Cleared when the player can act again (below).
    Future.delayed(const Duration(milliseconds: 3000), () {
      if (mounted && _bannerAlert == message) {
        setState(() => _bannerAlert = null);
      }
    });
  }

  @override
  void dispose() {
    AudioService.instance.playLobbyBgm();
    super.dispose();
  }

  void _startWaitTimer() {
    Future.delayed(const Duration(seconds: 1), () {
      if (!mounted) return;
      final app = context.read<AppState>();
      if (app.match != null) return;
      setState(() {
        _waitSeconds++;
      });
      // Only reconnect if the socket is genuinely idle/disconnected so we
      // never abort an in-flight cold-start handshake or fallback retry.
      if (_waitSeconds % 8 == 0 &&
          _waitSeconds < 28 &&
          !app.socket.connected &&
          !app.socket.isConnecting) {
        debugPrint('[GameScreen] Reconnecting idle socket at $_waitSeconds seconds...');
        app.reconnectSocket();
      }
      // Silent retry for offline bot matches only (never hijack a ranked queue).
      if (_waitSeconds % 6 == 0 &&
          _waitSeconds < 28 &&
          app.socket.connected &&
          app.lobbyStatus != LobbyStatus.queuing &&
          app.roomCode == null) {
        debugPrint('[GameScreen] Silent auto-retry at $_waitSeconds seconds...');
        app.startOffline(_lastMatchDifficulty ?? 'hard');
      }
      if (_waitSeconds >= 30) {
        setState(() {
          _waitTimedOut = true;
        });
        // Graceful automatic return to lobby if server takes too long
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted && app.match == null) {
            app.leaveMatch();
            Navigator.pushNamedAndRemoveUntil(context, '/lobby', (r) => false);
          }
        });
      } else {
        _startWaitTimer();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final viewport = MediaQuery.sizeOf(context);
    final isVeryNarrowPhone = viewport.width < 360;
    // Round 9: the Round 7/8 side-panel layout (score panel left,
    // hand fanned vertically right) is REVERTED. Sumit saw it live
    // and said the previous table was much better — the side layout
    // squeezed the hand into a thin strip and left the table mostly
    // empty. The game is back to the previous layout on every width:
    // centred score pill on top, oval table in the centre, hand
    // fanned horizontally along the bottom with big readable cards.
    final isCompactGameControls = viewport.width < 400;
    final isShortPhone = viewport.height < 700;
    final isPortraitPhone = viewport.width < viewport.height && viewport.width < 600;
    final isLandscapePhone = viewport.width > viewport.height && viewport.height < 520;

    // Auto-redirect to login if not logged in
    if (!app.isLoggedIn) {
      if (app.isAuthChecking) {
        return const Scaffold(
          backgroundColor: ArenaColors.ink,
          body: Center(child: CircularProgressIndicator(color: ArenaColors.gold)),
        );
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/', (r) => false);
        }
      });
      return const Scaffold(
        backgroundColor: ArenaColors.ink,
        body: Center(child: CircularProgressIndicator(color: ArenaColors.gold)),
      );
    }

    final match = app.match;

    if (match == null) {
      return Scaffold(
        backgroundColor: ArenaColors.ink,
        body: RoyalBackground(
          showSuits: true,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const VelvetCrest(size: 132, borderRadius: 28),
                  const SizedBox(height: 28),
                  Text(
                    _waitTimedOut
                        ? 'Arena is taking longer than expected\nReturning to Lobby…'
                        : (_waitSeconds >= 18
                            ? 'Waking up the Arena…\n(First match takes ~20s after idle)'
                            : (_waitSeconds >= 12
                                ? 'Dealing cards to Vector, Nova & Cipher…'
                                : (_waitSeconds >= 6
                                    ? 'Shuffling the 52-card deck…'
                                    : 'Entering the Arena…'))),
                    textAlign: TextAlign.center,
                    style: ArenaText.ui(
                      color: ArenaColors.cream,
                      size: 16,
                      weight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: 190,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        backgroundColor: ArenaColors.gold.withValues(alpha: 0.2),
                        valueColor: const AlwaysStoppedAnimation<Color>(ArenaColors.gold),
                        minHeight: 4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  TextButton.icon(
                    onPressed: () {
                      app.leaveMatch();
                      Navigator.pushNamedAndRemoveUntil(context, '/lobby', (r) => false);
                    },
                    icon: const Icon(Icons.arrow_back_rounded, color: ArenaColors.creamMuted, size: 18),
                    label: Text(
                      'Back to Lobby',
                      style: ArenaText.ui(color: ArenaColors.creamMuted, size: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (match.id != _lastMatchId) {
      _lastMatchId = match.id;
      _resultDismissed = false;
      _prevMyTens = app.myTeam == 'A' ? match.captures.a.tens : match.captures.b.tens;
      _prevOppTens = app.myTeam == 'A' ? match.captures.b.tens : match.captures.a.tens;
      _burstLabel = null;
      _trumpStampSuit = null;
    }

    // A sticky illegal-tap hint ("Wait — it's not your turn yet.")
    // clears the moment the turn changes to the player.
    final isMyTurnNow = match.players.any(
      (pl) => pl.userId == app.userId && pl.seat == match.currentTurnSeat,
    );
    if (_bannerSticky && isMyTurnNow && !_wasMyTurn) {
      // Round 10: a hint the player only just tapped ("Wait — it's
      // not your turn yet.") must stay readable for at least 1.5s.
      // The turn can change a frame after the tap, and clearing
      // instantly made the tap look like a silent no-op (Round 9:
      // the first 9♥ tap showed nothing; the second played it).
      const minShow = Duration(milliseconds: 1500);
      final shownFor =
          DateTime.now().difference(_bannerShownAt ?? DateTime.now());
      if (shownFor >= minShow) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() { _bannerAlert = null; _bannerSticky = false; });
        });
      } else {
        final shownMessage = _bannerAlert;
        Future.delayed(minShow - shownFor, () {
          if (mounted && _bannerSticky && _bannerAlert == shownMessage) {
            setState(() { _bannerAlert = null; _bannerSticky = false; });
          }
        });
      }
    }
    _wasMyTurn = isMyTurnNow;

    // Detect trick winner & Ten-capture celebration bursts
    final curMyTens = app.myTeam == 'A' ? match.captures.a.tens : match.captures.b.tens;
    final curOppTens = app.myTeam == 'A' ? match.captures.b.tens : match.captures.a.tens;
    final gainedTen = curMyTens > _prevMyTens;
    final lostTen = curOppTens > _prevOppTens;
    final tensDelta = (curMyTens - _prevMyTens) + (curOppTens - _prevOppTens);
    _prevMyTens = curMyTens;
    _prevOppTens = curOppTens;

    if (match.completedTricksCount > _lastTrickCount) {
      final winner = match.lastTrickWinner;
      if (winner != null) {
        final team = match.lastTrickWinnerTeam;
        final isMyTeam = team == app.myTeam;
        _lastTrickLabel = 'Last: $winner (${isMyTeam ? "You" : "Opp"})';
      }
      if (winner != null) {
        final isMyTeam = match.lastTrickWinnerTeam == app.myTeam;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {
            _trickWinnerMessage = gainedTen
                ? '+${curMyTens > 0 ? tensDelta : 1} Ten captured by $winner!'
                : (isMyTeam
                    ? 'Your Team ($winner) took the trick'
                    : 'Opponents ($winner) took the trick');
            _burstSeq++;
            if (gainedTen) {
              _burstLabel = tensDelta > 1 ? '+$tensDelta Tens!' : '+1 Ten!';
              _burstSublabel = '$winner secured it for your team';
              _burstColor = ArenaColors.gold;
              _burstIsTen = true;
              _shakeTrigger++;
            } else if (lostTen) {
              _burstLabel = 'Ten Lost';
              _burstSublabel = '$winner captured a golden 10';
              _burstColor = ArenaColors.ruby;
              _burstIsTen = true;
              _shakeTrigger++;
            } else {
              _burstLabel = isMyTeam ? 'Trick Won' : 'Trick Taken';
              _burstSublabel = winner;
              _burstColor = isMyTeam ? ArenaColors.emerald : ArenaColors.ruby;
              _burstIsTen = false;
            }
          });
          if (gainedTen) {
            AudioService.instance.playPowerSuit();
            AudioService.instance.hapticHeavy();
          } else {
            AudioService.instance.playTrickWin();
            AudioService.instance.hapticMedium();
          }
          Future.delayed(const Duration(milliseconds: 2200), () {
            if (mounted) setState(() => _trickWinnerMessage = null);
          });
        });
      }
    }
    _lastTrickCount = match.completedTricksCount;

    // Error notification (HUD banner, NOT bottom snackbar)
    if (app.errorMessage != null) {
      final msg = app.errorMessage!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        app.clearError();
        _showBannerAlert(msg, Icons.error_outline_rounded, ArenaColors.danger, sticky: true);
      });
    }

    // In-match announcement (e.g. player left / inactive bot replacement)
    if (app.matchAnnouncement != null) {
      final announcement = app.matchAnnouncement!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        app.clearMatchAnnouncement();
        _showBannerAlert(
          announcement,
          Icons.smart_toy_rounded,
          ArenaColors.goldSoft,
        );
      });
    }

    // Detect power suit selection -> dramatic Trump Reveal Stamp + micro-shake
    if (match.powerSuit != null && _lastPowerSuit == null) {
      final selector = match.players
          .firstWhere((p) => p.seat == match.firstPlayerSeat, orElse: () => match.players.first)
          .username;
      final suit = match.powerSuit!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _trumpStampSuit = suit;
          _trumpStampBy = selector;
          _shakeTrigger++;
        });
        AudioService.instance.playPowerSuit();
        AudioService.instance.hapticMedium();
      });
    }
    _lastPowerSuit = match.powerSuit;
    final modeLabel = match.mode == 'ranked'
        ? (isVeryNarrowPhone ? 'RANKED' : 'RANKED ARENA')
        : match.mode == 'private'
            ? (isVeryNarrowPhone ? 'CUSTOM' : 'CUSTOM SALON')
            : (isVeryNarrowPhone ? 'BOT MATCH' : 'BOT COMBAT');

    // Royal Casino room (poker reference): the old game_bg.png photo —
    // a chrome/cyan sci-fi table — is gone. The drawn wood-rim oval in
    // GameTable IS the table now, on a code-drawn felt background.
    //
    // PR-QA (CR-4): wrap in PopScope so browser back or device back button
    // prompts the player to confirm before abandoning an in-progress match.
    return PopScope(
      canPop: match.phase == 'complete',
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _confirmQuit(context, app);
      },
      child: RoyalBackground(
        showSuits: false,
        backdropAsset: ArenaAssets.gameBackdrop,
        ambientMotion: true,
        showDiagonalSplit: true,
        motionIntensity: 0.68,
        showLightRays: true,
        child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          toolbarHeight: isLandscapePhone ? 40 : (isShortPhone ? 50 : kToolbarHeight),
          leadingWidth: isCompactGameControls ? 82 : 56,
          leading: isCompactGameControls
              ? Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 44),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => _confirmQuit(context, app),
                    icon: const Icon(Icons.exit_to_app_rounded, size: 17),
                    label: Text(
                      isVeryNarrowPhone ? 'EXIT' : 'LEAVE',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                )
              : IconButton(
                  tooltip: 'Leave Match',
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70, size: 18),
                  onPressed: () => _confirmQuit(context, app),
                ),
          centerTitle: true,
          title: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isVeryNarrowPhone ? 7 : (isCompactGameControls ? 10 : 14),
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: (match.mode == 'ranked'
                      ? const Color(0xFFFFB703)
                      : match.mode == 'private'
                          ? const Color(0xFFD4A017)
                          : const Color(0xFF00E5C4))
                  .withOpacity(0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: (match.mode == 'ranked'
                        ? const Color(0xFFFFB703)
                        : match.mode == 'private'
                            ? const Color(0xFFD4A017)
                            : const Color(0xFF00E5C4))
                    .withOpacity(0.35),
                width: 1.0,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: match.mode == 'ranked'
                        ? const Color(0xFFFFB703)
                        : match.mode == 'private'
                            ? const Color(0xFFD4A017)
                            : const Color(0xFF00E5C4),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  modeLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                    color: match.mode == 'ranked'
                        ? const Color(0xFFFFB703)
                        : match.mode == 'private'
                            ? const Color(0xFFD4A017)
                            : const Color(0xFF00E5C4),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (isPortraitPhone || isLandscapePhone)
              IconButton(
                tooltip: isLandscapePhone ? 'Portrait mode' : 'Rotate horizontal for best view',
                icon: Icon(
                  isLandscapePhone
                      ? Icons.stay_current_portrait_rounded
                      : Icons.screen_rotation_rounded,
                  color: ArenaColors.emerald,
                  size: 19,
                ),
                onPressed: () => _toggleOrientationHint(isLandscapePhone),
              ),
            if (isCompactGameControls)
              PopupMenuButton<String>(
                tooltip: 'Game options',
                icon: const Icon(Icons.more_vert_rounded, color: Colors.white70, size: 22),
                color: ArenaColors.panel,
                onSelected: (action) {
                  if (action == 'restart') {
                    _confirmRestart(context, app);
                  } else if (action == 'sound') {
                    setState(() {
                      final next = !AudioService.instance.soundEnabled;
                      AudioService.instance.setSoundEnabled(next);
                      AudioService.instance.setMusicEnabled(next);
                    });
                  } else if (action == 'rules') {
                    _showQuickRules(context);
                  }
                },
                itemBuilder: (context) => [
                  if (match.players.any((p) => p.isBot) && match.mode != 'ranked')
                    const PopupMenuItem(
                      value: 'restart',
                      child: Row(children: [
                        Icon(Icons.refresh_rounded, color: Color(0xFFFFB703), size: 18),
                        SizedBox(width: 10),
                        Text('Restart Match'),
                      ]),
                    ),
                  PopupMenuItem(
                    value: 'sound',
                    child: Row(children: [
                      Icon(
                        AudioService.instance.soundEnabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        color: const Color(0xFF00E5C4),
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Text(AudioService.instance.soundEnabled ? 'Mute Sound' : 'Unmute Sound'),
                    ]),
                  ),
                  const PopupMenuItem(
                    value: 'rules',
                    child: Row(children: [
                      Icon(Icons.menu_book_rounded, color: Colors.white70, size: 18),
                      SizedBox(width: 10),
                      Text('Game Rules'),
                    ]),
                  ),
                ],
              )
            else ...[
              if (match.players.any((p) => p.isBot) && match.mode != 'ranked')
                IconButton(
                  tooltip: 'Restart Match',
                  icon: const Icon(Icons.refresh_rounded, color: Color(0xFFFFB703), size: 20),
                  onPressed: () => _confirmRestart(context, app),
                ),
              IconButton(
                tooltip: AudioService.instance.soundEnabled ? 'Mute Sound' : 'Unmute Sound',
                icon: Icon(
                  AudioService.instance.soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  color: AudioService.instance.soundEnabled ? const Color(0xFF00E5C4) : Colors.white38,
                  size: 20,
                ),
                onPressed: () {
                  setState(() {
                    final next = !AudioService.instance.soundEnabled;
                    AudioService.instance.setSoundEnabled(next);
                    AudioService.instance.setMusicEnabled(next);
                  });
                },
              ),
              IconButton(
                tooltip: 'Game Rules',
                icon: const Icon(Icons.menu_book_rounded, color: Colors.white70, size: 20),
                onPressed: () => _showQuickRules(context),
              ),
              const SizedBox(width: 6),
            ],
          ],
        ),
        body: SafeArea(
          child: Stack(
            children: [
              // Main game area — the previous table layout on
              // every width: centred score pill on top, oval table
              // in the centre, hand fanned along the bottom.
              Column(
                children: [
                  // Esports HUD Scoreboard
                  CapturesBar(
                    captures: match.captures,
                    completedTricks: match.completedTricksCount,
                    myTeam: app.myTeam,
                    powerSuit: match.powerSuit,
                    trickWinnerMessage: _trickWinnerMessage,
                    lastTrickWinnerLabel: _lastTrickLabel,
                    compactLandscape: isLandscapePhone,
                    teammateName: match.players
                        .where((p) => (p.seat - app.mySeat + 4) % 4 == 2)
                        .firstOrNull
                        ?.username,
                    opponentNames: match.players
                        .where((p) =>
                            (p.seat - app.mySeat + 4) % 4 == 1 ||
                            (p.seat - app.mySeat + 4) % 4 == 3)
                        .map((p) => p.username)
                        .join(' & '),
                  ),
                  // Power-suit phase banner — in the Column, above
                  // the table, so it can never cover a player chip.
                  // (Round 11: the old centred emblem inside the
                  // table overlapped the bottom player's avatar/name
                  // on short screens, because the table area shrinks
                  // to ~135px while the picker and hand are showing.)
                  if (match.phase == 'power-select')
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 2),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F1B2D).withOpacity(0.85),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: const Color(0xFFFF8C1A), width: 1),
                        ),
                        child: const Text(
                          '👑  SELECTING TRUMP SUIT',
                          style: TextStyle(
                            color: Color(0xFFFF8C1A),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ),
                  // Table Arena (Clean, transparent, seamlessly integrating with table art)
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: TableShake(
                            triggerCount: _shakeTrigger,
                            amplitude: 5.5,
                            child: GameTable(
                              match: match,
                              mySeat: app.mySeat,
                              tilt3d: _tableTilt3d,
                              onPlayerTap: (player) {
                                if (player.isBot || player.userId == app.userId || player.userId.isEmpty) return;
                                _showPlayerProfileSheet(context, app, player);
                              },
                            ),
                          ),
                        ),

                        // Trick win / Golden Ten capture celebration burst
                        if (_burstLabel != null)
                          Positioned.fill(
                            child: Center(
                              child: CaptureBurstOverlay(
                                key: ValueKey('burst-$_burstSeq'),
                                label: _burstLabel!,
                                sublabel: _burstSublabel,
                                accentColor: _burstColor,
                                isTenCapture: _burstIsTen,
                                onComplete: () {
                                  if (mounted) setState(() => _burstLabel = null);
                                },
                              ),
                            ),
                          ),

                        // Dramatic Trump Reveal crest slam
                        if (_trumpStampSuit != null)
                          Positioned.fill(
                            child: TrumpRevealStamp(
                              key: ValueKey('trump-$_trumpStampSuit'),
                              suit: _trumpStampSuit!,
                              declarerName: _trumpStampBy,
                              onComplete: () {
                                if (mounted) setState(() => _trumpStampSuit = null);
                              },
                            ),
                          ),

                        // Emote picker (Bottom-Right)
                        Positioned(
                          bottom: 10,
                          right: 12,
                          child: EmotePicker(onEmote: (code) => app.sendEmote(code)),
                        ),

                        // Alert banner floats cleanly at the TOP of the table area
                        // (below CapturesBar, NEVER covering the scoreboard or clipping).
                        Positioned(
                          top: 6,
                          left: 12,
                          right: 12,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 280),
                            transitionBuilder: (child, animation) => SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0.0, -0.35),
                                end: Offset.zero,
                              ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
                              child: FadeTransition(opacity: animation, child: child),
                            ),
                            child: _bannerAlert == null
                                ? const SizedBox.shrink(key: ValueKey('empty_banner'))
                                : Center(
                                    key: ValueKey(_bannerAlert),
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 420),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        decoration: ShapeDecoration(
                                          color: ArenaColors.panel.withValues(alpha: 0.96),
                                          shape: BeveledRectangleBorder(
                                            borderRadius: BorderRadius.circular(8),
                                            side: BorderSide(
                                              color: (_bannerColor ?? ArenaColors.goldSoft).withValues(alpha: 0.85),
                                              width: 1.4,
                                            ),
                                          ),
                                          shadows: [
                                            BoxShadow(
                                              color: (_bannerColor ?? ArenaColors.goldSoft).withValues(alpha: 0.30),
                                              blurRadius: 16,
                                            ),
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.6),
                                              blurRadius: 12,
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              _bannerIcon ?? Icons.info_outline_rounded,
                                              color: _bannerColor ?? ArenaColors.goldSoft,
                                              size: 17,
                                            ),
                                            const SizedBox(width: 8),
                                            Flexible(
                                              child: Text(
                                                _bannerAlert!,
                                                maxLines: 2,
                                                softWrap: true,
                                                overflow: TextOverflow.ellipsis,
                                                style: ArenaText.ui(
                                                  color: ArenaColors.cream,
                                                  size: 12,
                                                  weight: FontWeight.w700,
                                                  height: 1.2,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        ),

                        // Floating emote display
                        if (app.latestEmote != null)
                          Positioned(
                            top: 40,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                                decoration: BoxDecoration(
                                  color: ArenaColors.panel.withOpacity(0.92),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: const Color(0xFF00E5C4).withOpacity(0.4), width: 1.5),
                                  boxShadow: [
                                    BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 14),
                                  ],
                                ),
                                child: Text(
                                  '${app.latestEmote!['username']}: ${_emoteEmoji(app.latestEmote!['emote'] as String? ?? '')}',
                                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Power Suit Picker Section
                  if (match.phase == 'power-select')
                    SizedBox(
                      // Round 10: the picker content needs ~134px;
                      // 144px on short screens leaves the table room
                      // (160px starved it — see the hand budget below).
                      height: isShortPhone ? 144.0 : 160.0,
                      child: (match.players.firstWhere((p) => p.userId == app.userId, orElse: () => match.players.first).seat == match.firstPlayerSeat)
                          ? PowerSuitPicker(onSelect: app.selectPower)
                          : Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                decoration: BoxDecoration(
                                  color: ArenaColors.panel.withOpacity(0.9),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: Colors.white.withOpacity(0.1)),
                                ),
                                child: Text(
                                  'Waiting for ${match.players.firstWhere((p) => p.seat == match.firstPlayerSeat).username} to select Power Suit...',
                                  style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                    ),

                  // Player Hand Area — Full-visibility 2-row deck on phones when > 7 cards
                  // so ALL 13 cards are readable and easy to tap at once without scrolling!
                  Builder(
                    builder: (context) {
                      final sw = MediaQuery.sizeOf(context).width;
                      final sh = MediaQuery.sizeOf(context).height;
                      final landscapePhone = sw > sh && sh < 520;
                      final isMobileHand = sw < 520 && !landscapePhone;
                      final handLen = match.hand.length;
                      final twoRowMobile = isMobileHand && handLen > 7 && match.phase != 'power-select';
                      var cw = landscapePhone
                          ? ((sw - 104) / math.max(handLen, 10)).clamp(44.0, 58.0).toDouble()
                          : (twoRowMobile
                              ? ((sw - 20) / 7.7).clamp(40.0, 50.0).toDouble()
                              : (sw < 360
                                  ? 50.0
                                  : sw < 450
                                      ? 56.0
                                      : (sw / 10).clamp(58.0, 74.0)));
                      if (sh < 600 && !landscapePhone) cw = cw.clamp(38.0, 44.0).toDouble();
                      if (sh < 700 && !twoRowMobile && !landscapePhone) cw = cw.clamp(44.0, 58.0).toDouble();
                      final pickerHeight = match.phase == 'power-select'
                          ? (landscapePhone ? 118.0 : (sh < 700 ? 144.0 : 160.0))
                          : 0.0;
                      final turnBarHeight = match.phase == 'playing' ? (landscapePhone ? 24.0 : 28.0) : 0.0;
                      final rowCount = twoRowMobile ? 2 : 1;
                      final handBoxHeight = twoRowMobile
                          ? (cw * 1.428 * 2) + 24
                          : (cw * 1.428) + (landscapePhone ? 22 : 34);
                      final reserved = (landscapePhone ? 40.0 : 56.0) +
                          (landscapePhone ? 42.0 : 114.0) +
                          pickerHeight +
                          turnBarHeight +
                          (landscapePhone ? 118.0 : (sh < 700 ? 78.0 : 96.0));
                      final handBudget =
                          (sh - reserved).clamp(72.0, twoRowMobile ? 260.0 : 236.0).toDouble();
                      // Round 10 guard: lower bound must never exceed upper bound.
                      final maxCw = math.max(
                        36.0,
                        (handBudget - (twoRowMobile ? 24 : 26)) / (1.428 * rowCount),
                      );
                      cw = cw.clamp(36.0, maxCw).toDouble();
                      final effectiveH = twoRowMobile
                          ? (cw * 1.428 * 2) + 24
                          : (cw * 1.428) + (landscapePhone ? 22 : 34);
                      final isMyTurnNow = match.players.any(
                        (p) => p.userId == app.userId && p.seat == match.currentTurnSeat,
                      );
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (match.phase == 'playing')
                            _TurnPulseStrip(
                              isMyTurn: isMyTurnNow,
                              isMobile: false,
                              handCount: handLen,
                              powerSuit: match.powerSuit,
                            ),
                          SizedBox(
                            height: math.min(effectiveH, handBoxHeight),
                            child: _showDealAnimation
                                ? const SizedBox.shrink()
                                : _HandArea(
                                    app: app,
                                    cardWidth: cw,
                                    autoSort: _autoSortHand,
                                    highlightLegal: _highlightLegal,
                                    isMobile: isMobileHand,
                                    twoRow: twoRowMobile,
                                    onIllegalTap: (reason) => _showBannerAlert(
                                      reason,
                                      Icons.info_outline_rounded,
                                      const Color(0xFFFFB703),
                                      sticky: true,
                                    ),
                                    onLegalPlay: () {
                                      if (_bannerSticky) {
                                        setState(() {
                                          _bannerAlert = null;
                                          _bannerSticky = false;
                                        });
                                      }
                                    },
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),

              // Deal Animation (First time only)
              if (_showDealAnimation)
                Positioned.fill(
                  child: DealAnimation(
                    onComplete: () {
                      if (mounted) setState(() => _showDealAnimation = false);
                    },
                  ),
                ),

              // Motion graphic inviting portrait mobile users to rotate horizontal
              if (!_showDealAnimation &&
                  isPortraitPhone &&
                  (!_rotateHintDismissed || _forceShowRotateHint) &&
                  match.phase != 'complete')
                Positioned.fill(
                  child: RotateLandscapeHint(
                    onDismiss: () {
                      if (mounted) {
                        setState(() {
                          _rotateHintDismissed = true;
                          _forceShowRotateHint = false;
                        });
                      }
                    },
                  ),
                ),

              // Match Result Overlay — compact dialog, NOT a full-screen
              // blocking panel (see match_result_overlay.dart). Hidden
              // the instant Home / Play Again is tapped (_resultDismissed)
              // so the buttons can never appear dead.
              if (match.phase == 'complete' && !_resultDismissed)
                Positioned.fill(
                  child: MatchResultOverlay(
                    match: match,
                    myTeam: app.myTeam,
                    rankUpdate: app.lastRankUpdate,
                    currentUserId: app.userId,
                    isFriend: app.isFriend,
                    onAddFriend: (uid, uname) async {
                      final ok = await app.sendFriendRequest(uname, userId: uid);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(ok ? 'Friend request sent to $uname' : (app.friendActionError ?? 'Could not send request'))),
                        );
                      }
                    },
                    onPlayAgain: () async {
                      final mode = match.mode;
                      debugPrint('[Game] Play Again tapped — leaving match');
                      setState(() {
                        _resultDismissed = true;
                        _showDealAnimation = true;
                        _lastTrickCount = 0;
                      });
                      app.leaveMatch();
                      // Let the leave reach the server before starting
                      // a new table, otherwise the old match can be
                      // re-broadcast and resurrect the finished game.
                      await Future.delayed(const Duration(milliseconds: 200));
                      if (!mounted) return;
                      if (mode == 'offline') {
                        app.startOffline(_lastMatchDifficulty ?? 'hard');
                      } else if (mode == 'ranked') {
                        app.queueRanked();
                        if (context.mounted) Navigator.pushReplacementNamed(context, '/matchmaking');
                      } else {
                        if (context.mounted) Navigator.pushReplacementNamed(context, '/lobby');
                      }
                    },
                    onHome: () {
                      // 1) Hide the modal immediately — instant feedback.
                      // 2) Leave the match (AppState ignores any later
                      //    re-broadcast of this finished match id).
                      // 3) Navigate after the frame, so the leave's
                      //    notifyListeners rebuild cannot race the push.
                      debugPrint('[Game] Home tapped — leaving match');
                      setState(() => _resultDismissed = true);
                      app.leaveMatch();
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted) return;
                        Navigator.of(context).pushNamedAndRemoveUntil(
                          '/lobby',
                          (route) => false,
                        );
                      });
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

  Future<void> _confirmQuit(BuildContext context, AppState app) async {
    // A finished match is not forfeited by leaving — say so, instead of
    // warning about losing "your active hand and progress".
    final isFinished = app.match?.phase == 'complete';
    if (_quitDialogOpen) return;
    _quitDialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ArenaColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.redAccent.withOpacity(0.3)),
        ),
        title: Row(children: [
          Icon(isFinished ? Icons.home_rounded : Icons.exit_to_app_rounded, color: isFinished ? const Color(0xFFFF8C1A) : Colors.redAccent, size: 22),
          const SizedBox(width: 10),
          Text(isFinished ? 'Back to Lobby?' : 'Leave Match?', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        ]),
        content: Text(
          isFinished
              ? 'This match is already finished. Return to the lobby?'
              : 'Are you sure you want to quit this match? Your active hand and progress will be forfeited.',
          style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isFinished ? 'Stay Here' : 'Stay in Game', style: const TextStyle(color: Color(0xFFFF8C1A), fontWeight: FontWeight.w700)),
          ),
          // Plain InkWell tap target with an opaque hit area, not
          // an ElevatedButton: quick taps on this button did nothing
          // in the Round 5 test.
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.pop(ctx, true),
              child: Ink(
                decoration: BoxDecoration(
                  color: isFinished ? const Color(0xFFFF8C1A) : Colors.redAccent,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                child: Text(
                  isFinished ? 'Back to Lobby' : 'Leave Match',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: isFinished ? ArenaColors.ink : Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    _quitDialogOpen = false;
    if (confirmed == true && context.mounted) {
      setState(() => _resultDismissed = true);
      app.leaveMatch();
      // Remove stale game/matchmaking routes. Leaving must never reveal an
      // older GameScreen which could restart or resurrect the previous match.
      Navigator.of(context).pushNamedAndRemoveUntil(
        '/lobby',
        (route) => false,
      );
    }
  }

  Future<void> _confirmRestart(BuildContext context, AppState app) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ArenaColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFFFFB703), width: 1.2),
        ),
        title: const Row(children: [
          Icon(Icons.refresh_rounded, color: Color(0xFFFFB703), size: 22),
          SizedBox(width: 10),
          Text('Restart Match?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        ]),
        content: const Text(
          'This will restart the table with a fresh deal. Ready to redeal?',
          style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFB703),
              foregroundColor: ArenaColors.ink,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restart Now', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      app.leaveMatch();
      app.startOffline(_lastMatchDifficulty ?? 'hard');
    }
  }

  void _showQuickRules(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: ArenaColors.panel,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Capture Tens Arena Rules', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFFFB703))),
            const SizedBox(height: 14),
            const _QuickRule('🎯', 'Capture the most 10s over 13 tricks! Most 10s wins; tied? Most cards, then most aces.'),
            const _QuickRule('🚫', 'First trick: no Power Suit cards and no 10s.'),
            const _QuickRule('⚡', 'Power Suit (Trump) beats all other suits regardless of card rank.'),
            const _QuickRule('🃏', 'Lead suit must be followed if you hold cards of that suit.'),
            const _QuickRule('⬆️', 'Card Rank: A > K > Q > J > 10 > 9 > 8 > 7 > 6 > 5 > 4 > 3 > 2.'),
            const _QuickRule('👥', '2v2 format: Work with your partner sitting across from you.'),
            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }

  void _showPlayerProfileSheet(BuildContext context, AppState app, MatchPlayer player) {
    final alreadyFriend = app.isFriend(player.userId);
    final isTeammate = player.team == app.myTeam;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: ArenaColors.panel.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: ArenaColors.gold.withValues(alpha: 0.45)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.6),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: isTeammate ? const Color(0xFF00E5C4).withOpacity(0.2) : Colors.white10,
                  child: Text(
                    player.username.isEmpty ? '?' : player.username[0].toUpperCase(),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: isTeammate ? const Color(0xFF00E5C4) : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  player.username,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  isTeammate ? 'Teammate • Team ${player.team}' : 'Opponent • Team ${player.team}',
                  style: const TextStyle(fontSize: 12, color: Colors.white54),
                ),
                const SizedBox(height: 16),
                if (alreadyFriend)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00E5C4).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, color: Color(0xFF00E5C4), size: 16),
                        SizedBox(width: 6),
                        Text('Already Friends', style: TextStyle(color: Color(0xFF00E5C4), fontWeight: FontWeight.bold)),
                      ],
                    ),
                  )
                else
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF8C1A),
                      foregroundColor: ArenaColors.ink,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final ok = await app.sendFriendRequest(player.username, userId: player.userId);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(ok
                                ? 'Friend request sent to ${player.username}!'
                                : (app.friendActionError ?? 'Could not send request')),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.person_add_rounded, size: 18),
                    label: const Text('Add Friend', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickRule extends StatelessWidget {
  const _QuickRule(this.icon, this.text);
  final String icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(icon, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.35))),
        ],
      ),
    );
  }
}

const _rankValues = {
  'A': 14, 'K': 13, 'Q': 12, 'J': 11, '10': 10,
  '9': 9, '8': 8, '7': 7, '6': 6, '5': 5, '4': 4, '3': 3, '2': 2,
};

/// The cards the local player may legally play RIGHT NOW, mirroring
/// backend/src/game/rules.ts legalCardsForSeat exactly. Round 10:
/// the frontend used to implement only follow-suit, so cards the UI
/// showed as playable were rejected by the server (must-play-higher,
/// off-suit-10 discard, first-trick "unless forced"), and taps during
/// the 2s trick-resolving window were judged against the just-
/// completed trick — whose lead suit and currentTurnSeat (the winner)
/// made a legal lead-suit card look illegal. Returns [] unless the
/// match is in 'playing' phase, it is the player's turn, and a power
/// suit is chosen.
List<ArenaCard> _legalCardsFor(
  MatchState match,
  List<ArenaCard> hand,
  String myTeam,
  bool isMyTurn,
) {
  if (match.phase != 'playing' || !isMyTurn || match.powerSuit == null) {
    return const [];
  }
  final trick = match.currentTrick;
  final leadSuit = trick?.leadSuit;
  var candidates = List<ArenaCard>.from(hand);
  if (leadSuit != null && hand.any((c) => c.suit == leadSuit)) {
    candidates = hand.where((c) => c.suit == leadSuit).toList();
    // Must play higher — but only after the first trick, and only
    // when the teammate is not currently winning the trick.
    if (trick != null &&
        trick.plays.isNotEmpty &&
        match.completedTricksCount > 0) {
      if (!_teammateCurrentlyWinning(trick, match.powerSuit!, myTeam)) {
        final highest = _highestRankInSuit(trick.plays, leadSuit);
        if (highest > 0) {
          final higher = candidates
              .where((c) => (_rankValues[c.rank] ?? 0) > highest)
              .toList();
          if (higher.isNotEmpty) candidates = higher;
        }
      }
    }
  }
  // Cannot discard off-suit 10s while holding more than 3 cards.
  if (leadSuit != null && hand.length > 3) {
    final restricted = candidates.where((c) {
      if (c.rank != '10') return true;
      if (c.suit == match.powerSuit) return true;
      if (c.suit == leadSuit) return true;
      return false;
    }).toList();
    if (restricted.isNotEmpty) candidates = restricted;
  }
  // First trick: no Power Suit cards and no 10s — unless forced
  // (every card in hand is restricted).
  if (match.completedTricksCount == 0) {
    final unrestricted = candidates.where((c) {
      return c.suit != match.powerSuit && c.rank != '10';
    }).toList();
    if (unrestricted.isNotEmpty) return unrestricted;
  }
  return candidates;
}

/// Is the local player's teammate currently winning this trick?
/// Mirrors backend rules.ts currentWinner: a power-suit play beats
/// any non-power play; otherwise the highest card of the lead suit
/// wins. Teams are seats 0,2 = A and 1,3 = B.
bool _teammateCurrentlyWinning(
  CurrentTrick trick,
  String powerSuit,
  String myTeam,
) {
  if (trick.plays.isEmpty || trick.leadSuit == null) return false;
  final powerPlays =
      trick.plays.where((p) => p.card.suit == powerSuit).toList();
  final pool = powerPlays.isNotEmpty
      ? powerPlays
      : trick.plays.where((p) => p.card.suit == trick.leadSuit).toList();
  TrickPlay best = pool.first;
  for (final p in pool) {
    if ((_rankValues[p.card.rank] ?? 0) > (_rankValues[best.card.rank] ?? 0)) {
      best = p;
    }
  }
  final winnerTeam = best.seat % 2 == 0 ? 'A' : 'B';
  return winnerTeam == myTeam;
}

int _highestRankInSuit(List<TrickPlay> plays, String suit) {
  var highest = 0;
  for (final p in plays) {
    if (p.card.suit == suit) {
      final v = _rankValues[p.card.rank] ?? 0;
      if (v > highest) highest = v;
    }
  }
  return highest;
}

/// Plain-words reason a card cannot be played right now, in the same
/// order the backend's assertLegalMove raises its errors — so the
/// message can never blame the wrong rule. Round 10: this used to
/// return the follow-suit message whenever the hand held a lead-suit
/// card, WITHOUT checking the tapped card's suit — so a diamond
/// tapped on a diamond lead was "rejected" with "You must follow
/// the lead suit (diamonds)".
String? _illegalReasonFor(
  ArenaCard card,
  MatchState match,
  List<ArenaCard> hand,
  bool isMyTurn,
  String myTeam,
) {
  // Not in a playable phase (trick being collected, power-select,
  // dealing): the tap landed between tricks, not on a real turn.
  if (match.phase != 'playing') {
    return 'Wait — the trick is being collected. Play when your turn starts.';
  }
  if (!isMyTurn) return "Wait — it's not your turn yet.";
  final leadSuit = match.currentTrick?.leadSuit;
  // Follow suit — only when the tapped card is actually OFF-suit.
  if (leadSuit != null &&
      card.suit != leadSuit &&
      hand.any((c) => c.suit == leadSuit)) {
    return 'You must follow the lead suit ($leadSuit) — play a $leadSuit card.';
  }
  if (match.completedTricksCount == 0 &&
      (card.rank == '10' ||
          (match.powerSuit != null && card.suit == match.powerSuit))) {
    return 'No Power Suit cards or 10s on the first trick.';
  }
  if (card.rank == '10' &&
      leadSuit != null &&
      card.suit != leadSuit &&
      card.suit != match.powerSuit &&
      hand.length > 3) {
    return "You can't throw away a 10 of another suit while you have more than 3 cards.";
  }
  // Every other rejection the server can raise is the higher rule:
  // the card follows suit but a higher card of the lead suit is
  // available and the teammate is not winning.
  return 'You must play a higher card if possible.';
}

/// Tap-time play decision, made from the CURRENT match state — not
/// the state at build time. Round 8 fixed the stale-build-time check;
/// Round 10 fixes what that check was judging: the old legality only
/// knew follow-suit, and it never checked the phase, so a tap during
/// the 2s trick-resolving window was judged against the completed
/// trick (wrong lead suit, winner as current turn). Now a legal card
/// always plays on the first tap, and the reason always names the
/// rule that actually blocks the card. Returns true when played.
/// The single tap path for playing a card (Round 11: drag-to-play
/// was removed — see _HandArea — so this is the only play path).
bool _tryPlayCard({
  required AppState app,
  required ArenaCard card,
  required void Function(String reason) onIllegalTap,
  required VoidCallback onLegalPlay,
}) {
  final m = app.match;
  if (m == null) return false;
  final nowMyTurn = m.players.any(
    (p) => p.userId == app.userId && p.seat == m.currentTurnSeat,
  );
  final legalIds =
      _legalCardsFor(m, m.hand, app.myTeam, nowMyTurn).map((c) => c.id).toSet();
  if (nowMyTurn && m.phase == 'playing' && legalIds.contains(card.id)) {
    onLegalPlay();
    app.playCard(card.id);
    return true;
  }
  final reason = _illegalReasonFor(card, m, m.hand, nowMyTurn, app.myTeam);
  if (reason != null) onIllegalTap(reason);
  return false;
}

// ── Hand Area with Auto-Sort & Legal Move Highlighting ───────────────────────

class _HandArea extends StatelessWidget {
  const _HandArea({
    required this.app,
    required this.cardWidth,
    required this.autoSort,
    required this.highlightLegal,
    this.isMobile = false,
    this.twoRow = false,
    this.onIllegalTap,
    this.onLegalPlay,
  });

  final AppState app;
  final double cardWidth;
  final bool autoSort;
  final bool highlightLegal;
  final bool isMobile;
  final bool twoRow;
  /// Called (with a plain-words reason) when the player taps a card
  /// they cannot play. Previously such taps did nothing at all.
  final void Function(String reason)? onIllegalTap;
  /// Called when the player plays a legal card — the game screen uses
  /// it to clear a sticky illegal-tap hint, so a stale hint ("You must
  /// follow the lead suit") cannot linger after the player complied.
  final VoidCallback? onLegalPlay;

  static const _suitValues = {
    'spades': 4,
    'hearts': 3,
    'diamonds': 2,
    'clubs': 1,
  };

  /// One tap path for both outcomes: _tryPlayCard re-checks
  /// playability at tap time against the CURRENT match state with
  /// the faithful legality (Round 10) — if the card is playable it
  /// plays, otherwise the player gets the plain-words reason
  /// instead of silence. Sound/haptics only on a real play.
  void _handleCardTap(AppState app, ArenaCard card) {
    final played = _tryPlayCard(
      app: app,
      card: card,
      onIllegalTap: (reason) => onIllegalTap?.call(reason),
      onLegalPlay: () => onLegalPlay?.call(),
    );
    if (played) {
      AudioService.instance.playCardPlace();
      AudioService.instance.hapticLight();
    }
  }

  @override
  Widget build(BuildContext context) {
    final match = app.match!;
    final isMyTurn = match.players.any(
      (p) => p.userId == app.userId && p.seat == match.currentTurnSeat,
    );
    // Round 11: NO Draggable wrapper on hand cards. The old code
    // wrapped playable cards in Draggable on desktop widths, and a
    // mouse's hit slop is 1.0 logical pixel (Flutter
    // computeHitSlop: PointerDeviceKind.mouse -> kPrecisePointerHitSlop).
    // ImmediateMultiDragGestureRecognizer resolves "accepted" as soon
    // as the pointer moves >1px — a normal mouse click drifts that far
    // — so the drag recognizer won the gesture arena and the tap
    // recognizer lost: the first tap was silently swallowed (the card
    // only raised / showed drag feedback), and the next click could
    // land on a neighbouring off-suit card, which the legality code
    // then rightly rejected with a follow-suit message. That is the
    // Round 10 turn-change tap failures (A-clubs, 8-hearts, K-diamonds):
    // the legality rules were already correct; the gesture layer was
    // misrouting the taps. Tapping is the only play interaction now.
    // Prepare hand
    final hand = List<ArenaCard>.from(match.hand);
    if (autoSort) {
      hand.sort((a, b) {
        final sA = _suitValues[a.suit] ?? 0;
        final sB = _suitValues[b.suit] ?? 0;
        if (sA != sB) return sB.compareTo(sA);
        final rA = _rankValues[a.rank] ?? 0;
        final rB = _rankValues[b.rank] ?? 0;
        return rB.compareTo(rA);
      });
    }

    final N = hand.length;

    // Round 10: the dim/highlight state uses the same faithful
    // legality as the tap handler, so a card the UI shows as
    // playable can never be rejected by the server. Outside
    // 'playing' (power-select, trick being collected) there is
    // nothing to highlight — every card looks normal.
    final legalIds = match.phase == 'playing'
        ? _legalCardsFor(match, match.hand, app.myTeam, isMyTurn)
            .map((c) => c.id)
            .toSet()
        : <String>{};

    return LayoutBuilder(
      builder: (context, constraints) {
        if (twoRow && N > 7) {
          final splitAt = (N + 1) ~/ 2;
          final topCards = hand.sublist(0, splitAt);
          final botCards = hand.sublist(splitAt);
          Widget buildRow(List<ArenaCard> slice) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(slice.length, (i) {
                final card = slice[i];
                final isLegal = match.phase == 'playing'
                    ? legalIds.contains(card.id)
                    : true;
                return Align(
                  key: ValueKey(card.id),
                  widthFactor: 1.0,
                  alignment: Alignment.center,
                  child: ArenaCardWidget(
                    key: ValueKey(card.id),
                    card: card,
                    powerSuit: match.powerSuit,
                    isLegal: highlightLegal ? isLegal : true,
                    onPlay: () => _handleCardTap(app, card),
                    onIllegalTap: () => _handleCardTap(app, card),
                    dimmed: !isMyTurn,
                    width: cardWidth,
                  ),
                );
              }),
            );
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                buildRow(topCards),
                const SizedBox(height: 8),
                buildRow(botCards),
              ],
            ),
          );
        }

        final aw = constraints.maxWidth - 16;
        double widthFactor = 1.0;
        double overlapWidth = cardWidth;
        final double minStrip = isMobile ? 38.0 : 28.0;
        if (N > 1) {
          final maxOverlap = (aw - cardWidth) / (N - 1);
          // On mobile keep >= 38px of each card visible so ranks, suits, and
          // thumb tap targets are big, bold, and unmistakable. Overflowing
          // hands smoothly scroll left-to-right starting at the leftmost card.
          overlapWidth = maxOverlap.clamp(minStrip, cardWidth);
          widthFactor = overlapWidth / cardWidth;
        }
        final rowWidth = N == 0
            ? 0.0
            : (N - 1) * overlapWidth + cardWidth + N * 6 * (cardWidth / 70);
        final overflows = rowWidth > aw + 6;

        return Stack(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: math.max(aw, rowWidth),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(N, (index) {
                      final card = hand[index];
                      final isLegal = match.phase == 'playing'
                          ? legalIds.contains(card.id)
                          : true;
                      final double fanAngle = N > 1
                          ? (index - (N - 1) / 2) * (isMobile ? 0.008 : 0.015)
                          : 0.0;
                      final double yOffset = N > 1
                          ? ((index - (N - 1) / 2).abs() * (isMobile ? 0.6 : 1.0)).toDouble()
                          : 0.0;

                      final cardWidget = ArenaCardWidget(
                        key: ValueKey(card.id),
                        card: card,
                        powerSuit: match.powerSuit,
                        isLegal: highlightLegal ? isLegal : true,
                        onPlay: () => _handleCardTap(app, card),
                        onIllegalTap: () => _handleCardTap(app, card),
                        dimmed: !isMyTurn,
                        width: cardWidth,
                      );

                      // Keyed uniformly by card id across ALL cards (Round 12 invariant).
                      Widget wrappedCard = Transform(
                        key: ValueKey(card.id),
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.001)
                          ..translate(0.0, yOffset, 0.0)
                          ..rotateZ(fanAngle),
                        alignment: Alignment.bottomCenter,
                        child: cardWidget,
                      );

                      return Align(
                        key: ValueKey(card.id),
                        widthFactor: index < N - 1 ? widthFactor : 1.0,
                        alignment: Alignment.centerLeft,
                        child: wrappedCard,
                      );
                    }),
                  ),
                ),
              ),
            ),
            if (overflows) ...[
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 18,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          ArenaColors.ink.withValues(alpha: 0.72),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: 24,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerRight,
                        end: Alignment.centerLeft,
                        colors: [
                          ArenaColors.ink.withValues(alpha: 0.78),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: const Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: EdgeInsets.only(right: 2),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: ArenaColors.emerald,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

String _emoteEmoji(String code) {
  const map = {
    'nice': '👏 Nice!',
    'gg': '🤝 GG!',
    'oops': '😬 Oops!',
    'wow': '😲 Wow!',
    'hurry': '⏰ Hurry up!',
    'angry': '😤 Urgh!',
  };
  return map[code] ?? code;
}

/// Animated kinetic turn indicator strip above the player hand.
/// Gives immediate visual feedback when it's your turn to tap a card
/// and subtly tells mobile players to swipe when holding many cards.
class _TurnPulseStrip extends StatefulWidget {
  const _TurnPulseStrip({
    required this.isMyTurn,
    required this.isMobile,
    required this.handCount,
    this.powerSuit,
  });

  final bool isMyTurn;
  final bool isMobile;
  final int handCount;
  final String? powerSuit;

  @override
  State<_TurnPulseStrip> createState() => _TurnPulseStripState();
}

class _TurnPulseStripState extends State<_TurnPulseStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.isMyTurn;
    final showSwipe = widget.isMobile && widget.handCount >= 7;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final glow = Curves.easeInOut.transform(_pulse.value);
        final accent = active ? ArenaColors.emerald : ArenaColors.creamMuted;
        return Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Transform(
                transform: Matrix4.skewX(-0.2),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  decoration: BoxDecoration(
                    color: active
                        ? ArenaColors.emerald.withValues(alpha: 0.16 + 0.14 * glow)
                        : ArenaColors.panel.withValues(alpha: 0.72),
                    border: Border.all(
                      color: active
                          ? ArenaColors.emerald.withValues(alpha: 0.65 + 0.35 * glow)
                          : ArenaColors.cream.withValues(alpha: 0.16),
                      width: 1.1,
                    ),
                    boxShadow: [
                      if (active)
                        BoxShadow(
                          color: ArenaColors.emerald.withValues(alpha: 0.25 + 0.25 * glow),
                          blurRadius: 12 + 6 * glow,
                        ),
                    ],
                  ),
                  child: Transform(
                    transform: Matrix4.skewX(0.2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                            boxShadow: active
                                ? [
                                    BoxShadow(
                                      color: ArenaColors.emerald,
                                      blurRadius: 6 + 4 * glow,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          active ? 'YOUR TURN · TAP A CARD' : 'WAITING FOR TURN',
                          style: ArenaText.display(
                            size: 13.5,
                            weight: FontWeight.w900,
                            letterSpacing: 1.1,
                            color: active ? ArenaColors.emerald : ArenaColors.creamMuted,
                            fontStyle: FontStyle.italic,
                            height: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (showSwipe) ...[
                const SizedBox(width: 10),
                Text(
                  'SWIPE ↔',
                  style: ArenaText.ui(
                    size: 10,
                    weight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: ArenaColors.goldSoft.withValues(alpha: 0.65 + 0.3 * glow),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
