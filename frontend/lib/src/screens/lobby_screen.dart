import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import '../widgets/ambient_motion.dart';
import '../widgets/arena_fx.dart';
import '../widgets/arena_loading.dart';
import '../widgets/royal_widgets.dart';

import '../models/rank_info.dart';
import '../services/friend_lookup.dart';
import '../services/audio_service.dart';
import '../services/avatar_service.dart';
import '../widgets/arena_avatar.dart';
import '../state/app_state.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen>
    with TickerProviderStateMixin {
  final _roomCodeController = TextEditingController();
  final _friendUsernameController = TextEditingController();
  bool _showRoomPanel = false;
  /// One-shot guard for the auto-navigate below (see build): without it
  /// every rebuild while app.match != null re-pushed /game — so after
  /// Home/Leave, a stale match state bounced the lobby straight back
  /// to the game screen and Home looked dead.
  bool _navigationTriggered = false;
  bool _tutorialPromptChecked = false;
  bool _showingPartyInvite = false;
  bool _showingRoomInvite = false;

  late final AnimationController _entryCtrl;
  late final Animation<double> _entryAnim;

  late final AnimationController _floatCtrl;
  late final Animation<double> _floatAnim;
  Timer? _friendStatusTimer;

  @override
  void initState() {
    super.initState();
    AudioService.instance.playLobbyBgm();

    // PR-B (F5): refresh friend state when entering the lobby, so a
    // request that arrived while the player was in a game (or on a
    // stale socket) shows up at once instead of waiting for the next
    // friends:changed event.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final app = context.read<AppState>();
      app.fetchFriends();
      app.requestFriendStatuses();
    });

    _friendStatusTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted) {
        context.read<AppState>().requestFriendStatuses();
      }
    });

    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _entryAnim = CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOutCubic);
    _entryCtrl.forward();

    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    _floatAnim = Tween<double>(begin: -4.0, end: 4.0).animate(
      CurvedAnimation(parent: _floatCtrl, curve: Curves.easeInOut),
    );
    _maybePromptTutorial();
  }

  /// First visit only: offer the interactive tutorial / rules instead
  /// of dropping a new guest straight into the portals. The
  /// 'tutorial_completed' flag was previously write-only — nothing
  /// ever read it, so new players were never prompted.
  Future<void> _maybePromptTutorial() async {
    if (_tutorialPromptChecked) return;
    _tutorialPromptChecked = true;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('tutorial_completed') == true) return;
    if (!mounted) return;
    // Let the lobby settle first so the prompt does not fight the entry animation.
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ArenaColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: const Color(0xFFFFC857).withOpacity(0.4)),
        ),
        title: const Text(
          'New to Capture Tens?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Learn the rules in about 2 minutes — capture the most 10s over 13 tricks, and how the Power Suit works.',
          style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Skip for now'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('How to Play'),
          ),
        ],
      ),
    );
    // Remember the choice so this prompt never appears again —
    // whether the player skipped or opened the tutorial.
    await prefs.setBool('tutorial_completed', true);
    if (go == true && mounted) {
      Navigator.pushNamed(context, '/tutorial');
    }
  }

  @override
  void dispose() {
    _friendStatusTimer?.cancel();
    _roomCodeController.dispose();
    _friendUsernameController.dispose();
    _entryCtrl.dispose();
    _floatCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    // Auto-redirect to login if not logged in
    if (!app.isLoggedIn) {
      if (app.isAuthChecking) {
        return const Scaffold(
          backgroundColor: ArenaColors.ink,
          body: ArenaLoading(message: 'Loading the Arena…'),
        );
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/', (r) => false);
        }
      });
      return const Scaffold(
        backgroundColor: ArenaColors.ink,
        body: ArenaLoading(message: 'Loading the Arena…'),
      );
    }

    // Auto-navigate to game when match starts — one-shot only.
    if (app.match == null) {
      _navigationTriggered = false;
    } else if (!_navigationTriggered) {
      _navigationTriggered = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pushNamed(context, '/game');
        }
      });
    }

    // Show errors
    if (app.errorMessage != null) {
      final msg = app.errorMessage!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        app.clearError();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(msg),
              backgroundColor: ArenaColors.danger,
              behavior: SnackBarBehavior.floating,
            ),
          );
      });
    }

    // Show good news (new friend request, party invite sent/declined)
    // as a green toast. PR-B (F5/F7).
    if (app.infoMessage != null) {
      final msg = app.infoMessage!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        app.clearInfo();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: const Color(0xFF008A76),
            behavior: SnackBarBehavior.floating,
          ),
        );
      });
    }

    if (app.pendingPartyInvite != null && !_showingPartyInvite) {
      _showingPartyInvite = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) {
          _showingPartyInvite = false;
          return;
        }
        _showPartyInviteDialog(context, app);
      });
    }

    if (app.pendingRoomInvite != null && !_showingRoomInvite) {
      _showingRoomInvite = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) {
          _showingRoomInvite = false;
          return;
        }
        _showRoomInviteDialog(context, app);
      });
    }

    // Royal Casino room (poker reference): the old lobby_bg.png photo
    // (dark teal neon hall) is gone — felt background, drawn in code.
    return RoyalBackground(
      backdropAsset: ArenaAssets.lobbyBackdrop,
      showDiagonalSplit: true,
      motionIntensity: 0.95,
      showLightRays: true,
      child: Stack(
        children: [
          const Positioned.fill(
            child: KineticWatermarkTen(
              text: '10',
              alignment: Alignment(-0.98, 0.25),
              fontSize: 420,
              angle: -0.14,
              color: ArenaColors.gold,
              opacity: 0.06,
            ),
          ),
          const Positioned.fill(
            child: KineticWatermarkTen(
              text: 'ARENA',
              alignment: Alignment(1.04, -0.78),
              fontSize: 185,
              angle: -0.09,
              color: ArenaColors.emerald,
              opacity: 0.045,
            ),
          ),
          Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: FadeTransition(
                opacity: _entryAnim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.025),
                    end: Offset.zero,
                  ).animate(_entryAnim),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final isDesktop = w >= 1220;
                      final isTablet = w >= 740 && w < 1220;
                      final isShort = MediaQuery.sizeOf(context).height < 640;
                      final hPad = w < 480 ? 14.0 : 24.0;
                      return SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: hPad,
                          vertical: isShort ? 10 : 16,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1320),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // ── Top Command Bar ──────────────────────────────
                                _LobbyTopBar(
                                  app: app,
                                  onRules: () => _showRulesSheet(context),
                                  onTutorial: () =>
                                      Navigator.pushNamed(context, '/tutorial'),
                                  onFriends: () => _showFriendsSheet(context),
                                  onAchievements: () =>
                                      Navigator.pushNamed(context, '/achievements'),
                                  onSettings: () =>
                                      Navigator.pushNamed(context, '/settings'),
                                  onProfile: () =>
                                      Navigator.pushNamed(context, '/profile'),
                                ),
                                SizedBox(height: isShort ? 12 : 20),

                                // ── Active Matchmaking / Room Banners ────────────
                                if (app.lobbyStatus == LobbyStatus.queuing) ...[
                                  _QueueBanner(
                                    onCancel: app.leaveMatch,
                                    isParty: app.party != null,
                                  ),
                                  const SizedBox(height: 16),
                                ],

                                if (app.lobbyStatus == LobbyStatus.inRoom &&
                                    app.roomCode != null) ...[
                                  _RoomBanner(
                                    code: app.roomCode!,
                                    players: app.roomPlayers,
                                    playerNames: app.roomPlayerNames,
                                    playerCount: app.roomPlayerCount,
                                    capacity: app.roomCapacity,
                                    currentUserId: app.userId,
                                    onCopyCode: () {
                                      Clipboard.setData(
                                          ClipboardData(text: app.roomCode!));
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                            content: Text('Room code copied')),
                                      );
                                    },
                                    onInviteFriends: () =>
                                        _showInviteFriendsToRoomSheet(
                                            context, app, app.roomCode!),
                                    onStartWithBots: app.startRoomWithBots,
                                    onLeaveRoom: app.leaveRoom,
                                    isFriend: app.isFriend,
                                    onAddFriend: (uid, uname) async {
                                      final ok = await app.sendFriendRequest(
                                          uname,
                                          userId: uid);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                              content: Text(ok
                                                  ? 'Friend request sent to $uname'
                                                  : (app.friendActionError ??
                                                      'Could not send request'))),
                                        );
                                      }
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                ],

                                // ── Dynamic Responsive Body ──────────────────────
                                if (isDesktop)
                                  _buildWideLayout(context, app, compact: isShort)
                                else if (isTablet)
                                  _buildTabletLayout(context, app, compact: isShort)
                                else
                                  _buildNarrowLayout(context, app),

                                SizedBox(height: isShort ? 12 : 24),
                              ],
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
        ],
      ),
    );
  }

  // ── Wide Desktop / Tablet Layout ───────────────────────────────────────────
  // Round 7 — a NEW layout, not a recolour: a big oval felt table in
  // the CENTRE with the three game modes as round gold chips on its
  // rim, a small career plaque at the TOP LEFT, and the Friends panel
  // as a slim vertical strip on the RIGHT. The old structure (tall
  // rank card on the left + stacked mode rows in the middle) is gone.
  Widget _buildWideLayout(BuildContext context, AppState app,
      {bool compact = false}) {
    final rank = app.rankInfo ?? RankInfo.fromMmr(0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OperatorRankStrip(
          username: app.username,
          rankInfo: rank,
          onViewTiers: () => _showTiersSheet(context),
          onViewReplays: () => Navigator.pushNamed(context, '/replay'),
        ),
        if (app.party != null) ...[
          const SizedBox(height: 12),
          _PartyBanner(
            party: app.party!,
            currentUserId: app.userId,
            onPlayRanked: app.queueRanked,
            onLeave: app.leaveParty,
          ),
        ],
        SizedBox(height: compact ? 14 : 22),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildArenaCenter(context, app, compact: compact, isWide: true),
            ),
            const SizedBox(width: 22),
            SizedBox(
              width: 282,
              child: _FriendsPanel(
                app: app,
                onAdd: () => _showFriendsSheet(context),
                onRemove: (friendId, username) =>
                    _confirmRemoveFriend(context, app, friendId, username),
                onRemovePick: () => _showRemoveFriendPicker(context, app),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTabletLayout(BuildContext context, AppState app,
      {bool compact = false}) {
    final rank = app.rankInfo ?? RankInfo.fromMmr(0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OperatorRankStrip(
          username: app.username,
          rankInfo: rank,
          onViewTiers: () => _showTiersSheet(context),
          onViewReplays: () => Navigator.pushNamed(context, '/replay'),
        ),
        if (app.party != null) ...[
          const SizedBox(height: 12),
          _PartyBanner(
            party: app.party!,
            currentUserId: app.userId,
            onPlayRanked: app.queueRanked,
            onLeave: app.leaveParty,
          ),
        ],
        const SizedBox(height: 10),
        _SquadQuickBar(
          app: app,
          onOpenHub: () => _showFriendsSheet(context),
        ),
        SizedBox(height: compact ? 14 : 18),
        _buildArenaCenter(context, app, compact: compact, isWide: true),
        const SizedBox(height: 20),
        _FriendsPanel(
          app: app,
          onAdd: () => _showFriendsSheet(context),
          onRemove: (friendId, username) =>
              _confirmRemoveFriend(context, app, friendId, username),
          onRemovePick: () => _showRemoveFriendPicker(context, app),
        ),
      ],
    );
  }

  Widget _buildArenaCenter(BuildContext context, AppState app,
      {bool compact = false, bool isWide = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _EsportsPosterHand(
          floatAnim: _floatAnim,
          isWide: isWide,
          compact: compact,
          roomPanelOpen: _showRoomPanel,
          onPlayRanked: () {
            app.queueRanked();
            Navigator.pushNamed(context, '/matchmaking');
          },
          onPlayBots: () {
            app.startOffline('hard');
            Navigator.pushNamed(context, '/game');
          },
          onToggleRoom: () => setState(() => _showRoomPanel = !_showRoomPanel),
        ),

        // Expandable Private Room panel
        AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          child: _showRoomPanel
              ? Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: _PrivateRoomPanel(
                    controller: _roomCodeController,
                    onCreate: () => app.createRoom(),
                    onJoin: () {
                      final code = _roomCodeController.text.trim();
                      if (code.isEmpty) return;
                      app.joinRoom(code);
                    },
                  ),
                )
              : const SizedBox.shrink(),
        ),

        SizedBox(height: compact ? 14 : 18),

        // Sharp skewed utility pills: How to Play / Tutorial
        Row(
          children: [
            Expanded(
              child: _SkewOutlineAction(
                label: 'HOW TO PLAY',
                subtitle: 'Rules, trump & 4-Tens scoring',
                icon: Icons.menu_book_rounded,
                accent: ArenaColors.goldSoft,
                onTap: () => _showRulesSheet(context),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _SkewOutlineAction(
                label: 'TUTORIAL',
                subtitle: '2-minute interactive walkthrough',
                icon: Icons.school_rounded,
                accent: ArenaColors.emerald,
                onTap: () => Navigator.pushNamed(context, '/tutorial'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Dark emerald-lacquer Career Rating Plaque (matches Velvet Crown globally).
  Widget _CareerPlaque({
    required String? username,
    required RankInfo? rankInfo,
    required VoidCallback onViewTiers,
    required VoidCallback onViewReplays,
  }) {
    final rank = rankInfo ?? RankInfo.fromMmr(0);
    final tierColor = rank.color;
    return RoyalPanel(
      padding: const EdgeInsets.all(18),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Career rating',
                style: ArenaText.ui(
                  size: 11.5,
                  weight: FontWeight.w700,
                  color: ArenaColors.champagne.withValues(alpha: 0.8),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: tierColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: tierColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  rank.seasonDisplay,
                  style: ArenaText.ui(
                    color: tierColor,
                    weight: FontWeight.w800,
                    size: 10,
                    tabular: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              AnimatedBuilder(
                animation: _floatAnim,
                builder: (_, child) => Transform.translate(
                  offset: Offset(0, _floatAnim.value * 0.6),
                  child: child,
                ),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: tierColor.withValues(alpha: 0.55),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: tierColor.withValues(alpha: 0.28),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    rank.icon,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.military_tech_rounded,
                      color: tierColor,
                      size: 30,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      username ?? 'Guest Player',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ArenaText.display(
                        size: 16,
                        weight: FontWeight.w800,
                        color: ArenaColors.cream,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${rank.displayName} · ${rank.mmr} MMR',
                      style: ArenaText.ui(
                        size: 12,
                        weight: FontWeight.w700,
                        color: tierColor,
                        tabular: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: rank.progressInTier.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: ArenaColors.cream.withValues(alpha: 0.10),
              valueColor: AlwaysStoppedAnimation<Color>(tierColor),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Next ${rank.nextTierMmr}',
                style: ArenaText.ui(
                  color: ArenaColors.creamMuted.withValues(alpha: 0.7),
                  size: 11,
                  tabular: true,
                ),
              ),
              Text(
                'Peak ${rank.peakMmr}',
                style: ArenaText.ui(
                  color: ArenaColors.creamMuted.withValues(alpha: 0.7),
                  size: 11,
                  tabular: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              color: ArenaColors.inkSoft.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ArenaColors.gold.withValues(alpha: 0.16)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StatCell(label: 'WINS', value: '${rank.wins}', color: ArenaColors.emerald),
                Container(width: 1, height: 24, color: ArenaColors.gold.withValues(alpha: 0.14)),
                _StatCell(label: 'LOSSES', value: '${rank.losses}', color: ArenaColors.ruby),
                Container(width: 1, height: 24, color: ArenaColors.gold.withValues(alpha: 0.14)),
                _StatCell(label: 'RATE', value: rank.winRate, color: ArenaColors.goldSoft),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onViewTiers,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    side: BorderSide(color: ArenaColors.gold.withValues(alpha: 0.35)),
                    foregroundColor: ArenaColors.cream,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.leaderboard_rounded, size: 16, color: ArenaColors.goldSoft),
                  label: const Text('Tiers', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onViewReplays,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    side: BorderSide(color: ArenaColors.gold.withValues(alpha: 0.35)),
                    foregroundColor: ArenaColors.cream,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.history_rounded, size: 16, color: ArenaColors.goldSoft),
                  label: const Text('Replays', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Narrow Mobile Layout (Poster-first above the fold!) ────────────────────
  Widget _buildNarrowLayout(BuildContext context, AppState app) {
    final rank = app.rankInfo ?? RankInfo.fromMmr(0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OperatorRankStrip(
          username: app.username,
          rankInfo: rank,
          compact: true,
          onViewTiers: () => _showTiersSheet(context),
          onViewReplays: () => Navigator.pushNamed(context, '/replay'),
        ),
        if (app.party != null) ...[
          const SizedBox(height: 12),
          _PartyBanner(
            party: app.party!,
            currentUserId: app.userId,
            onPlayRanked: app.queueRanked,
            onLeave: app.leaveParty,
          ),
        ],
        const SizedBox(height: 10),
        _SquadQuickBar(
          app: app,
          onOpenHub: () => _showFriendsSheet(context),
        ),
        const SizedBox(height: 12),
        _buildArenaCenter(context, app, compact: true, isWide: false),
        const SizedBox(height: 18),
        _FriendsPanel(
          app: app,
          onAdd: () => _showFriendsSheet(context),
          onRemove: (friendId, username) =>
              _confirmRemoveFriend(context, app, friendId, username),
          onRemovePick: () => _showRemoveFriendPicker(context, app),
        ),
      ],
    );
  }

  /// PR-B (F1): the panel footer "Remove" button used to call onAdd —
  /// it opened the add-friend sheet and removed nothing. It now lists
  /// the player's friends so they can pick one to remove (the confirm
  /// step is the same as removing from a friend row).
  Future<void> _showRemoveFriendPicker(BuildContext context, AppState app) async {
    final accepted = app.friends.where((f) => f['status'] == 'accepted').toList();
    if (accepted.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No friends to remove yet')),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: ArenaColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: ArenaColors.gold.withOpacity(0.35)),
        ),
        title: const Text('Remove a friend', style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: accepted.length,
            itemBuilder: (_, index) {
              final f = accepted[index];
              final rawUser = f['user'];
              final user = rawUser is Map ? Map<String, dynamic>.from(rawUser) : <String, dynamic>{};
              final username = user['username']?.toString() ?? 'Unknown player';
              final friendId = f['id']?.toString() ?? '';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(username, style: const TextStyle(color: Colors.white)),
                trailing: TextButton(
                  onPressed: friendId.isEmpty
                      ? null
                      : () {
                          Navigator.pop(dialogContext);
                          _confirmRemoveFriend(context, app, friendId, username);
                        },
                  child: const Text('Remove', style: TextStyle(color: Colors.redAccent)),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// Remove a friend from the lobby's Friends panel (not only from
  /// inside the sheet): confirm first, then show plain-words feedback.
  Future<void> _confirmRemoveFriend(
    BuildContext context,
    AppState app,
    String friendId,
    String username,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF111827),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: ArenaColors.gold.withOpacity(0.35)),
        ),
        title: const Text('Remove friend?', style: TextStyle(color: Colors.white)),
        content: Text('Remove $username from your friends list?',
            style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep friend'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final ok = await app.removeFriend(friendId);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Friend removed' : (app.friendActionError ?? 'Could not remove friend')),
        backgroundColor: ok ? const Color(0xFF008A76) : Colors.redAccent.shade700,
      ),
    );
  }

  Widget _buildSectionHeader(String title, String subtitle) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(
            color: const Color(0xFFFFC857),
            borderRadius: BorderRadius.circular(2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFFC857).withOpacity(0.6),
                blurRadius: 10,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.5,
                color: Colors.white,
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.4)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGamePortals(BuildContext context, AppState app) {
    // The three portals, built once per layout: tall gold-bordered
    // cards in a row on wide screens (reference mockup), horizontal
    // rows on narrow screens. One shared builder, so the layout can
    // only change when the available width crosses the breakpoint —
    // never between visits at the same width.
    List<Widget> portals({required bool vertical}) => [
          _GamePortalCard(
            vertical: vertical,
            themeColor: const Color(0xFFFFC857),
            badgeTag: 'COMPETITIVE 2v2',
            title: 'Ranked Match',
            subtitle: 'Climb competitive tiers and earn seasonal MMR points',
            icon: Icons.military_tech_rounded,
            perks: const ['⚡ +25 MMR / Win', '🏆 Tier Leaderboard', '👥 2v2 Teams'],
            ctaText: 'PLAY RANKED',
            onTap: () {
              app.queueRanked();
              Navigator.pushNamed(context, '/matchmaking');
            },
          ),
          _GamePortalCard(
            vertical: vertical,
            themeColor: const Color(0xFF00E5C4),
            badgeTag: 'SOLO PRACTICE',
            title: 'Bot Practice',
            subtitle: 'Hone your strategy against advanced neural AI bots',
            icon: Icons.smart_toy_rounded,
            perks: const ['🤖 Hard AI', '⚡ Instant Match', '🎯 Risk Free'],
            ctaText: 'PLAY PRACTICE',
            onTap: () {
              app.startOffline('hard');
              Navigator.pushNamed(context, '/game');
            },
          ),
          _GamePortalCard(
            vertical: vertical,
            themeColor: const Color(0xFFD4A017),
            badgeTag: 'CUSTOM ROOM',
            title: 'Private Room',
            subtitle: 'Create a private salon with custom codes for friends or bots',
            icon: Icons.group_add_rounded,
            perks: const ['🔒 Private Code', '👥 Custom Squads', '🤖 Fill with Bots'],
            ctaText: _showRoomPanel ? 'HIDE ROOM PANEL' : 'HOST OR JOIN ROOM',
            onTap: () {
              setState(() => _showRoomPanel = !_showRoomPanel);
            },
          ),
        ];

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 900) {
              final cards = portals(vertical: true);
              return SizedBox(
                height: 330,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 16),
                    Expanded(child: cards[1]),
                    const SizedBox(width: 16),
                    Expanded(child: cards[2]),
                  ],
                ),
              );
            }
            final cards = portals(vertical: false);
            return Column(
              children: [
                cards[0],
                const SizedBox(height: 16),
                cards[1],
                const SizedBox(height: 16),
                cards[2],
              ],
            );
          },
        ),

        const SizedBox(height: 16),

        // ── How to Play ─────────────────────────────────────────────────
        // Text-labelled entry in the lobby body (previously only a small
        // top-bar icon / overflow item, easy to miss).
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showRulesSheet(context),
                icon: const Icon(Icons.menu_book_rounded, color: Color(0xFFFFC857), size: 20),
                label: const Text('How to Play'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFFFC857), width: 1.2),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => Navigator.pushNamed(context, '/tutorial'),
                icon: const Icon(Icons.school_rounded, color: Color(0xFFFFC857), size: 20),
                label: const Text('Interactive Tutorial'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withOpacity(0.2)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),

        // Custom room drawer
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOutCubic,
          child: _showRoomPanel
              ? Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: _PrivateRoomPanel(
                    controller: _roomCodeController,
                    onCreate: () => app.createRoom(),
                    onJoin: () {
                      final code = _roomCodeController.text.trim();
                      if (code.isEmpty) return;
                      app.joinRoom(code);
                    },
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }


  void _showRulesSheet(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close Rules',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, _, __) => SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 520,
                  maxHeight: (MediaQuery.sizeOf(ctx).height * 0.84).clamp(380.0, 640.0),
                ),
                child: Container(
                  decoration: ShapeDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [ArenaColors.panelElevated, ArenaColors.inkSoft],
                    ),
                    shape: BeveledRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: ArenaColors.gold.withValues(alpha: 0.7), width: 1.6),
                    ),
                    shadows: [
                      BoxShadow(color: ArenaColors.gold.withValues(alpha: 0.2), blurRadius: 30),
                      BoxShadow(color: Colors.black.withValues(alpha: 0.8), blurRadius: 34),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: const _RulesSheet(),
                ),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (ctx, anim, _, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0)
              .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutBack)),
          child: child,
        ),
      ),
    );
  }

  void _showFriendsSheet(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close Squad & Requests',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, _, __) => SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 500,
                  maxHeight: (MediaQuery.sizeOf(ctx).height * 0.84).clamp(380.0, 640.0),
                ),
                child: _FriendsSheet(controller: _friendUsernameController),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  void _showPartyInviteDialog(BuildContext context, AppState app) {
    final invite = app.pendingPartyInvite;
    if (invite == null) {
      if (mounted) setState(() => _showingPartyInvite = false);
      return;
    }
    final partyId = invite['partyId']?.toString();
    app.pendingPartyInvite = null;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 380,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          decoration: BoxDecoration(
            color: const Color(0xFF111827),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ArenaColors.gold.withValues(alpha: 0.6), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.7),
                blurRadius: 28,
                spreadRadius: 4,
              ),
              BoxShadow(
                color: ArenaColors.gold.withValues(alpha: 0.15),
                blurRadius: 16,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/vip_invite_seal.png',
                width: 72,
                height: 72,
                errorBuilder: (_, __, ___) => const Icon(Icons.group_add_rounded, color: ArenaColors.gold, size: 54),
              ),
              const SizedBox(height: 14),
              const Text(
                'PARTY INVITATION',
                style: TextStyle(
                  color: ArenaColors.gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 10),
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
                  children: [
                    TextSpan(
                      text: invite['from'] ?? 'A player',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    const TextSpan(text: ' invited you to team up for '),
                    const TextSpan(
                      text: 'Ranked 2v2 Duo',
                      style: TextStyle(color: ArenaColors.gold, fontWeight: FontWeight.bold),
                    ),
                    const TextSpan(text: ' matches as partners!'),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        app.declinePartyInvite(partyId);
                        Navigator.pop(context);
                      },
                      child: const Text('Decline'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ArenaColors.gold,
                        foregroundColor: const Color(0xFF07090F),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        elevation: 4,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        if (partyId != null) app.acceptPartyInvite(partyId);
                        Navigator.pop(context);
                      },
                      child: const Text('Accept & Team Up', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ).then((_) {
      if (mounted) {
        setState(() => _showingPartyInvite = false);
      }
    });
  }

  void _showRoomInviteDialog(BuildContext context, AppState app) {
    final invite = app.pendingRoomInvite;
    if (invite == null) {
      if (mounted) setState(() => _showingRoomInvite = false);
      return;
    }
    final roomCode = invite['code']?.toString();
    app.pendingRoomInvite = null;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 380,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          decoration: BoxDecoration(
            color: const Color(0xFF111827),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ArenaColors.gold.withValues(alpha: 0.6), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.7),
                blurRadius: 28,
                spreadRadius: 4,
              ),
              BoxShadow(
                color: ArenaColors.gold.withValues(alpha: 0.15),
                blurRadius: 16,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/vip_invite_seal.png',
                width: 72,
                height: 72,
                errorBuilder: (_, __, ___) => const Icon(Icons.meeting_room_rounded, color: ArenaColors.gold, size: 54),
              ),
              const SizedBox(height: 14),
              const Text(
                'VIP ROOM INVITATION',
                style: TextStyle(
                  color: ArenaColors.gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 10),
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
                  children: [
                    TextSpan(
                      text: invite['from'] ?? 'A friend',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    const TextSpan(text: ' invited you to join Private Table '),
                    TextSpan(
                      text: '${invite['code']}',
                      style: const TextStyle(
                        color: ArenaColors.gold,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const TextSpan(text: '. Take your seat!'),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        app.declineRoomInvite();
                        Navigator.pop(context);
                      },
                      child: const Text('Decline'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ArenaColors.gold,
                        foregroundColor: const Color(0xFF07090F),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        elevation: 4,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        if (roomCode != null) app.acceptRoomInvite(roomCode);
                        Navigator.pop(context);
                      },
                      child: const Text('Join Table', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ).then((_) {
      if (mounted) {
        setState(() => _showingRoomInvite = false);
      }
    });
  }

  void _showInviteFriendsToRoomSheet(BuildContext context, AppState app, String roomCode) {
    final accepted = app.friends.where((f) => f['status'] == 'accepted').toList();
    final currentMemberIds = app.roomPlayers
        .map((p) => p['userId']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final sw = MediaQuery.sizeOf(ctx).width;
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: sw < 600 ? double.infinity : 480),
              child: RoyalPanel(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.group_add_rounded, color: ArenaColors.gold, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Invite Friends to Room $roomCode',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close_rounded, color: Colors.white54),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (accepted.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'No friends added yet. Add friends by username to invite them directly!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white54, fontSize: 13),
                        ),
                      )
                    else ...[
                      const Text(
                        'Select an online friend to send an instant room invite:',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 280),
                        child: ListView(
                          shrinkWrap: true,
                          children: accepted.map((f) {
                            final rawUser = f['user'];
                            final user = rawUser is Map ? Map<String, dynamic>.from(rawUser) : <String, dynamic>{};
                            final fUsername = user['username']?.toString() ?? 'Unknown';
                            final fUserId = user['id']?.toString() ?? '';
                            final online = app.friendOnlineStatus[fUserId] ?? (user['status'] == 'online');
                            final inThisRoom = currentMemberIds.contains(fUserId);

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                radius: 16,
                                backgroundColor: ArenaColors.gold.withOpacity(0.15),
                                child: Text(
                                  fUsername.isEmpty ? '?' : fUsername[0].toUpperCase(),
                                  style: const TextStyle(color: ArenaColors.gold, fontWeight: FontWeight.bold),
                                ),
                              ),
                              title: Text(
                                fUsername,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                inThisRoom
                                    ? 'Already in room'
                                    : online
                                        ? 'Online'
                                        : 'Offline',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: inThisRoom
                                      ? Colors.white38
                                      : online
                                          ? ArenaColors.emerald
                                          : Colors.white38,
                                ),
                              ),
                              trailing: inThisRoom
                                  ? const Text('Joined', style: TextStyle(color: Colors.white38, fontSize: 12))
                                  : ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: online
                                            ? ArenaColors.gold
                                            : Colors.white.withOpacity(0.1),
                                        foregroundColor: online
                                            ? const Color(0xFF07090F)
                                            : Colors.white38,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      ),
                                      onPressed: inThisRoom || !online
                                          ? null
                                          : () {
                                              app.inviteToRoom(fUserId);
                                              Navigator.pop(ctx);
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text('Room invite sent to $fUsername!')),
                                              );
                                            },
                                      icon: const Icon(Icons.send_rounded, size: 14),
                                      label: const Text('Invite', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                    ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showTiersSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.7,
        child: Container(
          decoration: const BoxDecoration(
            color: ArenaColors.panelLight,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Competitive Tiers',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 8),
              const Text('Win: +25 RP  |  Loss: -15 RP',
                  style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.separated(
                  itemCount: RankInfo.tiers.length,
                  separatorBuilder: (_, __) => const Divider(color: Colors.white10),
                  itemBuilder: (context, index) {
                    final tier = RankInfo.tiers.reversed.toList()[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Image.asset(tier.icon, height: 32, width: 32),
                      title: Text(tier.name, style: TextStyle(color: tier.color, fontWeight: FontWeight.bold)),
                      trailing: Text('${tier.min} RP',
                          style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white12,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Top Command Bar
// ═══════════════════════════════════════════════════════════════════════════════

class _LobbyTopBar extends StatelessWidget {
  const _LobbyTopBar({
    required this.app,
    required this.onRules,
    required this.onTutorial,
    required this.onFriends,
    required this.onAchievements,
    required this.onSettings,
    required this.onProfile,
  });

  final AppState app;
  final VoidCallback onRules;
  final VoidCallback onTutorial;
  final VoidCallback onFriends;
  final VoidCallback onAchievements;
  final VoidCallback onSettings;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final sw = MediaQuery.of(context).size.width;
    final isCompact = sw < 680;

    return Row(
      children: [
        // Velvet Crown crest & Cinzel wordmark
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            VelvetCrest(
              size: isCompact ? 38 : 48,
              borderRadius: isCompact ? 11 : 14,
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ShaderMask(
                  shaderCallback: (bounds) =>
                      ArenaColors.goldGradient.createShader(bounds),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      (isCompact ? 'Capture Tens' : 'Capture Tens Arena').toUpperCase(),
                      style: ArenaText.display(
                        size: isCompact ? 20 : 25,
                        weight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 1.2,
                        height: 0.95,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ),
                if (!isCompact)
                  Text(
                    'SEASON 1 · 2V2 ARENA',
                    style: ArenaText.ui(
                      size: 10,
                      weight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: ArenaColors.emerald,
                      height: 1.2,
                    ),
                  ),
              ],
            ),
          ],
        ),

        const Spacer(),

        // Floating tactical esports action tiles + beveled Operator tag
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isCompact) ...[
              _TacticalIconTile(
                tooltip: 'Game Rules',
                icon: Icons.menu_book_rounded,
                accent: ArenaColors.goldSoft,
                onTap: onRules,
              ),
              const SizedBox(width: 6),
              _TacticalIconTile(
                tooltip: 'Interactive Tutorial',
                icon: Icons.school_rounded,
                accent: ArenaColors.emerald,
                onTap: onTutorial,
              ),
              const SizedBox(width: 6),
              _TacticalIconTile(
                tooltip: 'Achievements',
                icon: Icons.emoji_events_rounded,
                accent: ArenaColors.gold,
                onTap: onAchievements,
              ),
              const SizedBox(width: 6),
            ] else ...[
              PopupMenuButton<String>(
                tooltip: 'More',
                color: ArenaColors.panel,
                shape: BeveledRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: ArenaColors.gold.withValues(alpha: 0.45)),
                ),
                onSelected: (val) {
                  if (val == 'rules') onRules();
                  if (val == 'tutorial') onTutorial();
                  if (val == 'achievements') onAchievements();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'rules',
                    child: Row(children: [
                      Icon(Icons.menu_book_rounded, color: ArenaColors.goldSoft, size: 18),
                      SizedBox(width: 10),
                      Text('Rules', style: TextStyle(color: Colors.white, fontSize: 13)),
                    ]),
                  ),
                  const PopupMenuItem(
                    value: 'tutorial',
                    child: Row(children: [
                      Icon(Icons.school_rounded, color: ArenaColors.emerald, size: 18),
                      SizedBox(width: 10),
                      Text('Tutorial', style: TextStyle(color: Colors.white, fontSize: 13)),
                    ]),
                  ),
                  const PopupMenuItem(
                    value: 'achievements',
                    child: Row(children: [
                      Icon(Icons.emoji_events_rounded, color: ArenaColors.gold, size: 18),
                      SizedBox(width: 10),
                      Text('Achievements', style: TextStyle(color: Colors.white, fontSize: 13)),
                    ]),
                  ),
                ],
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: ShapeDecoration(
                    color: ArenaColors.panel.withValues(alpha: 0.88),
                    shape: BeveledRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                      side: BorderSide(color: ArenaColors.cream.withValues(alpha: 0.16)),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.more_horiz_rounded, color: ArenaColors.cream, size: 20),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Stack(
              clipBehavior: Clip.none,
              children: [
                _TacticalIconTile(
                  tooltip: 'Squad & Requests',
                  icon: Icons.groups_rounded,
                  accent: ArenaColors.emerald,
                  onTap: onFriends,
                ),
                if (app.incomingRequestCount > 0)
                  Positioned(
                    right: -3,
                    top: -3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: ArenaColors.gold,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: ArenaColors.gold.withValues(alpha: 0.85),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                      child: Text(
                        '${app.incomingRequestCount}',
                        textAlign: TextAlign.center,
                        style: ArenaText.ui(
                          color: ArenaColors.ink,
                          size: 10,
                          weight: FontWeight.w800,
                          tabular: true,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 6),
            _TacticalIconTile(
              tooltip: 'Settings',
              icon: Icons.settings_rounded,
              accent: ArenaColors.creamMuted,
              onTap: onSettings,
            ),
            if (!isCompact) ...[
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 10),
                width: 1.5,
                height: 24,
                transform: Matrix4.skewX(-0.22),
                color: ArenaColors.gold.withValues(alpha: 0.35),
              ),
            ] else
              const SizedBox(width: 8),
            // Beveled Operator Profile Tag
            _OperatorTagButton(
              username: app.username ?? 'Player',
              compact: isCompact,
              onTap: onProfile,
            ),
          ],
        ),
      ],
    );
  }
}

class _TopIconButton extends StatelessWidget {
  const _TopIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.iconColor,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      iconSize: 20,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(8),
      onPressed: onTap,
      icon: Icon(icon, color: iconColor ?? Colors.white70),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Player Rank Showcase Hero Card (Left Column)
// ═══════════════════════════════════════════════════════════════════════════════

class _RankShowcaseCard extends StatelessWidget {
  const _RankShowcaseCard({
    required this.username,
    required this.rankInfo,
    required this.floatAnim,
    required this.onViewTiers,
    required this.onViewReplays,
  });

  final String? username;
  final RankInfo? rankInfo;
  final Animation<double> floatAnim;
  final VoidCallback onViewTiers;
  final VoidCallback onViewReplays;

  @override
  Widget build(BuildContext context) {
    final rank = rankInfo ?? RankInfo.fromMmr(0);
    final tierColor = rank.color;

    return GlassPanel(
      borderRadius: 20,
      padding: const EdgeInsets.all(20),
      // Cream casino plaque (gold-trimmed cream card), not the old
      // dark-navy panel.
      backgroundColor: const Color(0xFFF5EFE0).withOpacity(0.97),
      border: Border.all(color: const Color(0xFFFFC857).withOpacity(0.6), width: 1.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Card Header with Season Pip
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'CAREER RATING',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF1E2940).withOpacity(0.55),
                  letterSpacing: 2.0,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: tierColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  rank.seasonDisplay,
                  style: TextStyle(
                    color: tierColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Floating 3D Rank Trophy Crest
          Center(
            child: AnimatedBuilder(
              animation: floatAnim,
              builder: (context, child) {
                return Transform.translate(
                  offset: Offset(0, floatAnim.value),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Radial aura glow
                      Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: tierColor.withOpacity(0.35),
                              blurRadius: 36,
                              spreadRadius: 8,
                            ),
                          ],
                        ),
                      ),
                      Image.asset(rank.icon, height: 90, width: 90),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          // Player Name & Tier Title
          Center(
            child: Text(
              username ?? 'Guest Player',
              style: ArenaText.display(
                size: 19,
                weight: FontWeight.w900,
                color: const Color(0xFF10241A),
                letterSpacing: 0.6,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              '${rank.displayName}  ·  ${rank.mmr} MMR',
              style: ArenaText.ui(
                size: 13,
                weight: FontWeight.w800,
                color: const Color(0xFF5C4200),
                tabular: true,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // MMR Progress to Next Tier (high-contrast track on ivory plaque)
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: rank.progressInTier.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: const Color(0xFF10241A).withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(tierColor),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Next: ${rank.nextTierMmr} MMR',
                style: TextStyle(color: const Color(0xFF1E2940).withOpacity(0.5), fontSize: 11),
              ),
              Text(
                'Peak: ${rank.peakMmr} MMR',
                style: TextStyle(color: const Color(0xFF1E2940).withOpacity(0.5), fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Stats Badge Matrix
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E2940).withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF1E2940).withOpacity(0.12)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StatCell(label: 'WINS', value: '${rank.wins}', color: const Color(0xFF00E5C4)),
                Container(width: 1, height: 26, color: const Color(0xFF1E2940).withOpacity(0.12)),
                _StatCell(label: 'LOSSES', value: '${rank.losses}', color: Colors.redAccent),
                Container(width: 1, height: 26, color: const Color(0xFF1E2940).withOpacity(0.12)),
                _StatCell(label: 'WIN RATE', value: rank.winRate, color: const Color(0xFFFFC857)),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Quick Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onViewTiers,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: const Color(0xFF1E2940).withOpacity(0.25)),
                    foregroundColor: const Color(0xFF1E2940).withOpacity(0.85),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.leaderboard_rounded, size: 16),
                  label: const Text('Tier List', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onViewReplays,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: const Color(0xFF1E2940).withOpacity(0.25)),
                    foregroundColor: const Color(0xFF1E2940).withOpacity(0.85),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.history_rounded, size: 16),
                  label: const Text('Replays', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w900,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: const Color(0xFF1E2940).withOpacity(0.55),
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Luxury 3D Game Portal Card
// ═══════════════════════════════════════════════════════════════════════════════

class _GamePortalCard extends StatefulWidget {
  const _GamePortalCard({
    required this.themeColor,
    required this.badgeTag,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.perks,
    required this.ctaText,
    required this.onTap,
    this.vertical = false,
  });

  final Color themeColor;
  final String badgeTag;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<String> perks;
  final String ctaText;
  final VoidCallback onTap;
  /// Tall card (crest on top, gold button at the bottom) for the
  /// wide-screen 3-column row, like the reference mockup.
  final bool vertical;

  @override
  State<_GamePortalCard> createState() => _GamePortalCardState();
}

class _GamePortalCardState extends State<_GamePortalCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        setState(() => _isHovered = true);
        AudioService.instance.playCardClick();
      },
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: () {
          AudioService.instance.playButtonTap();
          AudioService.instance.hapticSelection();
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          transform: _isHovered
              ? (Matrix4.identity()
                ..setEntry(3, 2, 0.001)
                ..translate(0.0, -6.0, 0.0))
              : Matrix4.identity(),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                widget.themeColor.withOpacity(_isHovered ? 0.20 : 0.10),
                ArenaColors.panel.withOpacity(0.9),
              ],
            ),
            border: Border.all(
              color: widget.themeColor.withOpacity(_isHovered ? 0.70 : 0.25),
              width: _isHovered ? 1.5 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.themeColor.withOpacity(_isHovered ? 0.25 : 0.05),
                blurRadius: _isHovered ? 28 : 12,
                spreadRadius: _isHovered ? 3 : 0,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isMobile = constraints.maxWidth < 480;

                Widget ctaButton({bool fullWidth = false}) {
                  return Container(
                    width: fullWidth ? double.infinity : null,
                    alignment: fullWidth ? Alignment.center : null,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.lerp(widget.themeColor, Colors.white, 0.25)!,
                          widget.themeColor,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: Color.lerp(widget.themeColor, Colors.black, 0.28)!,
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Color.lerp(widget.themeColor, Colors.black, 0.45)!,
                          offset: const Offset(0, 2.5),
                          blurRadius: 0,
                        ),
                        if (_isHovered)
                          BoxShadow(
                            color: widget.themeColor.withValues(alpha: 0.42),
                            blurRadius: 18,
                            spreadRadius: 1,
                          ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
                      mainAxisAlignment: fullWidth ? MainAxisAlignment.center : MainAxisAlignment.start,
                      children: [
                        Text(
                          widget.ctaText,
                          style: ArenaText.ui(
                            color: ArenaColors.ink,
                            weight: FontWeight.w800,
                            size: 13,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: ArenaColors.ink,
                        ),
                      ],
                    ),
                  );
                }

                // Tall card: crest on top, gold button pinned to the
                // bottom — the wide-screen row from the reference mockup.
                if (widget.vertical) {
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: widget.themeColor.withOpacity(0.14),
                            border: Border.all(
                              color: widget.themeColor.withOpacity(0.5),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: widget.themeColor.withOpacity(0.3),
                                blurRadius: 16,
                              ),
                            ],
                          ),
                          child: Icon(
                            widget.icon,
                            color: widget.themeColor,
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: widget.themeColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            widget.badgeTag,
                            style: TextStyle(
                              color: widget.themeColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.subtitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withOpacity(0.55),
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: widget.perks.map((p) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                p,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.75),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const Spacer(),
                        ctaButton(fullWidth: true),
                      ],
                    ),
                  );
                }

                return Padding(
                  padding: EdgeInsets.all(isMobile ? 14 : 20),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left: Glowing Portal Crest
                          Container(
                            width: isMobile ? 48 : 64,
                            height: isMobile ? 48 : 64,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.themeColor.withOpacity(0.14),
                              border: Border.all(
                                color: widget.themeColor.withOpacity(0.5),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: widget.themeColor.withOpacity(0.3),
                                  blurRadius: 16,
                                ),
                              ],
                            ),
                            child: Icon(
                              widget.icon,
                              color: widget.themeColor,
                              size: isMobile ? 24 : 32,
                            ),
                          ),
                          SizedBox(width: isMobile ? 12 : 20),

                          // Middle: Mode Information & Perks
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Badge Tag
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: widget.themeColor.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    widget.badgeTag,
                                    style: TextStyle(
                                      color: widget.themeColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),

                                // Title
                                Text(
                                  widget.title,
                                  style: TextStyle(
                                    fontSize: isMobile ? 18 : 20,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 4),

                                // Subtitle
                                Text(
                                  widget.subtitle,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white.withOpacity(0.55),
                                    height: 1.3,
                                  ),
                                ),
                                const SizedBox(height: 10),

                                // Perks Row
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: widget.perks.map((p) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.06),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        p,
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.75),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),

                          if (!isMobile) ...[
                            const SizedBox(width: 16),
                            ctaButton(fullWidth: false),
                          ],
                        ],
                      ),
                      if (isMobile) ...[
                        const SizedBox(height: 14),
                        ctaButton(fullWidth: true),
                      ],
                    ],
                  ),
                );
              },
            ),
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Queue & Room Status Banners
// ═══════════════════════════════════════════════════════════════════════════════

class _QueueBanner extends StatelessWidget {
  const _QueueBanner({required this.onCancel, this.isParty = false});
  final VoidCallback onCancel;
  final bool isParty;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      backgroundColor: const Color(0xFF0C1524).withOpacity(0.6),
      border: Border.all(color: const Color(0xFF00E5C4).withOpacity(0.5)),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Color(0xFF00E5C4),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isParty ? 'RANKED DUO MATCHMAKING' : 'MATCHMAKING IN PROGRESS',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    color: Color(0xFFFFC857),
                  ),
                ),
                Text(
                  isParty
                      ? 'Searching for opponents for your party…'
                      : 'Searching for players of similar skill level…',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onCancel,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.redAccent),
              foregroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Cancel Queue'),
          ),
        ],
      ),
    );
  }
}

class _RoomBanner extends StatelessWidget {
  const _RoomBanner({
    required this.code,
    required this.players,
    required this.playerNames,
    required this.playerCount,
    required this.capacity,
    required this.currentUserId,
    required this.onCopyCode,
    required this.onInviteFriends,
    required this.onStartWithBots,
    required this.onLeaveRoom,
    required this.isFriend,
    required this.onAddFriend,
  });

  final String code;
  final List<Map<String, dynamic>> players;
  final List<String> playerNames;
  final int playerCount;
  final int capacity;
  final String? currentUserId;
  final VoidCallback onCopyCode;
  final VoidCallback onInviteFriends;
  final VoidCallback onStartWithBots;
  final VoidCallback onLeaveRoom;
  final bool Function(String? userId) isFriend;
  final void Function(String userId, String username) onAddFriend;

  @override
  Widget build(BuildContext context) {
    final sw = MediaQuery.sizeOf(context).width;
    final isMobile = sw < 600;

    return GlassPanel(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      backgroundColor: const Color(0xFF2A2113).withOpacity(0.75),
      border: Border.all(color: const Color(0xFFD4A017).withOpacity(0.55), width: 1.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: Room Code + Copy + Leave
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset(
                  'assets/images/vip_invite_seal.png',
                  width: 32,
                  height: 32,
                  errorBuilder: (_, __, ___) => const Icon(Icons.meeting_room_rounded, color: Color(0xFFFFC857), size: 26),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CUSTOM MATCH SALON',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.white54,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          code,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 4,
                            color: Color(0xFFFFC857),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy room code',
                          visualDensity: VisualDensity.compact,
                          onPressed: onCopyCode,
                          icon: const Icon(Icons.copy_rounded, color: Colors.white70, size: 16),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: onLeaveRoom,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent, width: 1),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.exit_to_app_rounded, size: 14),
                label: const Text('Leave', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Player Seats Roster (4 slots)
          const Text(
            'PLAYERS IN ROOM (4 SEATS)',
            style: TextStyle(fontSize: 10, color: Colors.white54, letterSpacing: 1.2, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Builder(
            builder: (context) {
              final myIndex = players.indexWhere((p) => p['userId']?.toString() == currentUserId);
              final effectiveMyIndex = myIndex >= 0 ? myIndex : 0;

              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(4, (index) {
                  final isMe = index == effectiveMyIndex && index < players.length;
                  final isTeammate = (index - effectiveMyIndex).abs() == 2;
                  final roleName = isMe
                      ? 'You'
                      : isTeammate
                          ? 'Teammate'
                          : 'Opponent';

                  if (index < players.length) {
                    final p = players[index];
                    final uName = p['username']?.toString() ?? 'Player';
                    final uId = p['userId']?.toString() ?? '';
                    final playerIsMe = uId == currentUserId;
                    final alreadyFriend = isFriend(uId);

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: playerIsMe
                              ? ArenaColors.gold.withOpacity(0.6)
                              : isTeammate
                                  ? ArenaColors.emerald.withOpacity(0.55)
                                  : Colors.white24,
                          width: playerIsMe || isTeammate ? 1.2 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: playerIsMe
                                ? ArenaColors.gold
                                : isTeammate
                                    ? ArenaColors.emerald
                                    : Colors.white24,
                            child: Text(
                              uName.isEmpty ? '?' : uName[0].toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: playerIsMe || isTeammate ? const Color(0xFF07090F) : Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            playerIsMe ? '$uName (You)' : '$uName ($roleName)',
                            style: TextStyle(
                              color: playerIsMe
                                  ? Colors.white
                                  : isTeammate
                                      ? ArenaColors.emerald
                                      : Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (!playerIsMe) ...[
                            const SizedBox(width: 6),
                            if (alreadyFriend)
                              const Icon(Icons.check_circle, size: 14, color: ArenaColors.emerald)
                            else
                              InkWell(
                                onTap: () => onAddFriend(uId, uName),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: ArenaColors.gold.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    '+ Friend',
                                    style: TextStyle(color: ArenaColors.gold, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    );
                  } else {
                    return InkWell(
                      onTap: onInviteFriends,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: isTeammate ? ArenaColors.emerald.withOpacity(0.08) : Colors.white.withOpacity(0.04),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isTeammate ? ArenaColors.emerald.withOpacity(0.4) : Colors.white12,
                            style: BorderStyle.solid,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isTeammate ? Icons.handshake_rounded : Icons.person_add_rounded,
                              size: 16,
                              color: isTeammate ? ArenaColors.emerald : ArenaColors.gold.withOpacity(0.7),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$roleName: + Invite',
                              style: TextStyle(
                                color: isTeammate ? ArenaColors.emerald : ArenaColors.gold.withOpacity(0.85),
                                fontSize: 12,
                                fontWeight: isTeammate ? FontWeight.bold : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                }),
              );
            },
          ),
          const SizedBox(height: 14),

          // Actions: Invite Friends + Start with Bots
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFC857),
                    foregroundColor: const Color(0xFF07090F),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: onInviteFriends,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: const Text('Invite Friends', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E2738),
                    foregroundColor: const Color(0xFFFFC857),
                    side: const BorderSide(color: Color(0xFFFFC857), width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: onStartWithBots,
                  icon: const Icon(Icons.smart_toy, size: 18),
                  label: Text(
                    playerCount >= 4 ? 'Match Ready' : 'Start with Bots',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrivateRoomPanel extends StatelessWidget {
  const _PrivateRoomPanel({
    required this.controller,
    required this.onCreate,
    required this.onJoin,
  });

  final TextEditingController controller;
  final VoidCallback onCreate;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final sw = MediaQuery.of(context).size.width;
    final isMobile = sw < 560;

    return GlassPanel(
      backgroundColor: ArenaColors.panel.withValues(alpha: 0.90),
      border: Border.all(color: const Color(0xFFD4A017).withOpacity(0.3)),
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFC857),
                    foregroundColor: const Color(0xFF07090F),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: onCreate,
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('Create New Room', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    '── OR JOIN WITH CODE ──',
                    style: TextStyle(color: Colors.white.withOpacity(0.35), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: 6,
                        decoration: InputDecoration(
                          hintText: 'ROOM CODE',
                          counterText: '',
                          filled: true,
                          fillColor: Colors.white.withOpacity(0.06),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        style: const TextStyle(
                          letterSpacing: 4,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white12,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: onJoin,
                      child: const Text('Join', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ],
            )
          : Row(
              children: [
                // Create Button
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFC857),
                      foregroundColor: const Color(0xFF07090F),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: onCreate,
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text('Create New Room', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 16),
                Text('OR', style: TextStyle(color: Colors.white.withOpacity(0.3), fontWeight: FontWeight.bold)),
                const SizedBox(width: 16),
                // Code field
                Expanded(
                  child: TextField(
                    controller: controller,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 6,
                    decoration: InputDecoration(
                      hintText: 'ROOM CODE',
                      counterText: '',
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.06),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                    style: const TextStyle(
                      letterSpacing: 4,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Join Button
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white12,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: onJoin,
                  child: const Text('Join', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
    );
  }
}

class _PartyBanner extends StatelessWidget {
  const _PartyBanner({
    required this.party,
    required this.onLeave,
    this.currentUserId,
    this.onPlayRanked,
  });

  final List<dynamic> party;
  final VoidCallback onLeave;
  final String? currentUserId;
  final VoidCallback? onPlayRanked;

  bool get isLeader =>
      party.isNotEmpty &&
      currentUserId != null &&
      party[0]['userId'] == currentUserId;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.all(14),
      backgroundColor: const Color(0xFFFFC857).withOpacity(0.12),
      border: Border.all(color: const Color(0xFFFFC857).withOpacity(0.4)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.group, color: Color(0xFFFFC857), size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your Party (${party.length}/2)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFFFC857),
                  ),
                ),
              ),
              TextButton(
                onPressed: onLeave,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Leave'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...party.asMap().entries.map((entry) {
            final idx = entry.key;
            final p = entry.value;
            final username = p['username']?.toString() ?? 'Player';
            final isPartyLeader = idx == 0;
            final isMe = p['userId'] == currentUserId;

            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(
                    isPartyLeader ? Icons.military_tech_rounded : Icons.person_rounded,
                    size: 16,
                    color: isPartyLeader ? ArenaColors.gold : Colors.white70,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$username${isMe ? ' (You)' : ''}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: isPartyLeader ? ArenaColors.gold.withOpacity(0.2) : Colors.white10,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      isPartyLeader ? 'Leader' : 'Partner',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isPartyLeader ? ArenaColors.gold : Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
          if (isLeader)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: ArenaColors.gold,
                foregroundColor: const Color(0xFF07090F),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: onPlayRanked,
              icon: const Icon(Icons.sports_esports_rounded, size: 18),
              label: const Text(
                'Play Ranked with Party',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.25),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2, color: ArenaColors.gold),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Waiting for leader to queue Ranked…',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Rules Bottom Sheet
// ═══════════════════════════════════════════════════════════════════════════════

class _RulesSheet extends StatelessWidget {
  const _RulesSheet();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
      child: ListView(
            children: [
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Icon(Icons.menu_book_rounded, color: ArenaColors.gold, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'HOW TO PLAY',
                      style: ArenaText.display(
                        size: 28,
                        weight: FontWeight.w900,
                        color: ArenaColors.goldHighlight,
                        fontStyle: FontStyle.italic,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: ArenaColors.creamMuted),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Capture Tens is a 4-player trick-taking card game played in teams of 2.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white54,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              _RuleSection(
                icon: '🎯',
                title: 'Objective',
                body: 'Capture the most 10s! The team with more 10s at the end of 13 tricks wins. '
                    'If tied, the team with the most total cards wins. '
                    'Still tied? Most aces breaks it.',
              ),
              _RuleSection(
                icon: '⚡',
                title: 'Power Suit (Trump)',
                body: 'The first player selects the Power Suit based on their first 5 cards. '
                    'Cards of the Power Suit beat all other suits.',
              ),
              _RuleSection(
                icon: '🔄',
                title: 'Gameplay',
                body: 'Each player plays 1 card per trick clockwise. '
                    'You MUST follow the lead suit if you can. '
                    'If you have no cards of the lead suit, you may play any card (including Power Suit).',
              ),
              _RuleSection(
                icon: '🚫',
                title: 'First Trick',
                body: 'On the very first trick, no Power Suit cards and no 10s can be played (unless you have no other option).',
              ),
              _RuleSection(
                icon: '📊',
                title: 'Card Ranking',
                body: 'A > K > Q > J > 10 > 9 > 8 > 7 > 6 > 5 > 4 > 3 > 2\n\n'
                    'Power suit always beats non-power suit cards, regardless of rank.',
              ),
              _RuleSection(
                icon: '🏆',
                title: 'Winning',
                body: 'After all 13 tricks:\n'
                    '1. Team with the most 10s wins\n'
                    '2. If tied on 10s → most total captured cards\n'
                    '3. If still tied → most aces',
              ),
              const SizedBox(height: 24),
              Center(
                child: TextButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Got it!'),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
    );
  }
}

class _RuleSection extends StatelessWidget {
  const _RuleSection({
    required this.icon,
    required this.title,
    required this.body,
  });

  final String icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(icon, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.white70,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Friends Bottom Sheet
// ═══════════════════════════════════════════════════════════════════════════════

class _FriendsSheet extends StatefulWidget {
  const _FriendsSheet({required this.controller});
  final TextEditingController controller;

  @override
  State<_FriendsSheet> createState() => _FriendsSheetState();
}

class _FriendsSheetState extends State<_FriendsSheet> {
  Timer? _searchDebounce;
  final Set<String> _busyKeys = {};
  bool _didLoad = false;
  bool _lookingUp = false;
  String? _directAddError;
  Timer? _statusTimer;
  // 0 = Squad, 1 = Requests (incoming & sent), 2 = Add / Search
  int _activeTab = 2;

  @override
  void initState() {
    super.initState();
    _statusTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted) context.read<AppState>().requestFriendStatuses();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didLoad) return;
    _didLoad = true;
    final app = context.read<AppState>();
    app.fetchFriends();
    app.requestFriendStatuses();
    final hasIncoming = app.friends.any(
      (f) => f["status"] == "pending" && f["isRequester"] != true,
    );
    final hasAccepted = app.friends.any((f) => f["status"] == "accepted");
    if (hasIncoming) {
      _activeTab = 1;
    } else if (hasAccepted) {
      _activeTab = 0;
    } else {
      _activeTab = 2;
    }
    if (widget.controller.text.trim().length >= 2) {
      _activeTab = 2;
      app.searchFriends(widget.controller.text.trim());
    }
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _searchDebounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    setState(() {});
    final app = context.read<AppState>();
    if (value.trim().length < 2) {
      app.searchFriends("");
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) context.read<AppState>().searchFriends(value);
    });
  }

  Future<void> _runAction(
    String key,
    Future<bool> Function() action,
    String successMessage,
  ) async {
    if (_busyKeys.contains(key)) return;
    setState(() => _busyKeys.add(key));
    final app = context.read<AppState>();
    final success = await action();
    if (!mounted) return;
    setState(() => _busyKeys.remove(key));
    final message = success ? successMessage : (app.friendActionError ?? "Could not update friend relationship");
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        backgroundColor: success ? const Color(0xFF008A76) : Colors.redAccent.shade700,
        behavior: SnackBarBehavior.floating,
      ));
  }

  /// PR-B (F2/F3): the big "Send friend request" button used to fire
  /// the request straight at whatever was typed — a partial name 404'd
  /// with "User not found", and a duplicate username could send the
  /// request to the wrong account. Now it looks the name up exactly
  /// first, then:
  /// - no match: a plain-words "no player with that name" error;
  /// - one match: a confirm dialog showing the exact player;
  /// - several matches: a picker so the player chooses the right one.
  /// The request itself is sent by user id, never by bare username.
  Future<void> _sendDirectRequest() async {
    final app = context.read<AppState>();
    final typed = widget.controller.text.trim();
    if (typed.length < 2 || _lookingUp) return;
    setState(() {
      _lookingUp = true;
      _directAddError = null;
    });
    final matches = await app.lookupExactFriend(typed);
    if (!mounted) return;
    setState(() => _lookingUp = false);
    if (matches == null) {
      setState(() => _directAddError = app.friendActionError ?? 'Could not look up that player — please try again.');
      return;
    }
    final outcome = resolveFriendLookup(matches);
    switch (outcome.outcome) {
      case FriendLookupOutcome.none:
        setState(() => _directAddError = "No player called '$typed' — check the spelling and try again.");
      case FriendLookupOutcome.one:
        await _confirmSendRequest(outcome.single!);
      case FriendLookupOutcome.many:
        await _pickDuplicateToAdd(matches);
    }
  }

  /// Confirm dialog for a single exact match: the player sees the
  /// exact account (name, online state, relationship) before anything
  /// is sent.
  Future<void> _confirmSendRequest(Map<String, dynamic> user) async {
    final app = context.read<AppState>();
    final username = user['username']?.toString() ?? 'Player';
    final id = user['id']?.toString() ?? '';
    final online = user['status'] == 'online';
    final relation = user['relationship'] is Map
        ? Map<String, dynamic>.from(user['relationship'] as Map)
        : null;
    final relStatus = relation?['status']?.toString();
    final relRequester = relation?['isRequester'] == true;
    final alreadyFriends = relStatus == 'accepted';
    final alreadySent = relStatus == 'pending' && relRequester;
    final incomingPending = relStatus == 'pending' && !relRequester;
    final joined = _joinedLabel(user['createdAt']?.toString());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: ArenaColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: ArenaColors.gold.withValues(alpha: 0.35)),
        ),
        title: const Text('Send friend request?', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _avatar(username, online: online),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(username, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(
                        online ? 'Online' : 'Offline',
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      if (joined != null)
                        Text(joined, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              alreadyFriends
                  ? 'You are already friends with $username.'
                  : alreadySent
                      ? 'You already sent $username a friend request.'
                      : incomingPending
                          ? '$username already sent you a friend request — accept it from the list below instead.'
                          : 'Send a friend request to $username?',
              style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          if (!alreadyFriends && !alreadySent && !incomingPending)
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFC857),
                foregroundColor: const Color(0xFF1E2940),
              ),
              child: const Text('Send request'),
            ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runAction(
      'direct:$id',
      () => app.sendFriendRequest(username, userId: id.isEmpty ? null : id),
      'Friend request sent',
    );
  }

  /// Several accounts share the typed name: list them (with the date
  /// each joined, so they can be told apart) and let the player pick
  /// the exact one to send to.
  Future<void> _pickDuplicateToAdd(List<Map<String, dynamic>> matches) async {
    final chosen = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: ArenaColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: ArenaColors.gold.withValues(alpha: 0.35)),
        ),
        title: const Text('Several players have that name', style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: matches.length,
            itemBuilder: (_, index) {
              final user = matches[index];
              final username = user['username']?.toString() ?? 'Player';
              final online = user['status'] == 'online';
              final joined = _joinedLabel(user['createdAt']?.toString());
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _avatar(username, online: online),
                title: Text(username, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: Text(
                  [online ? 'Online' : 'Offline', if (joined != null) joined].join(' • '),
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                trailing: TextButton(
                  onPressed: () => Navigator.pop(dialogContext, user),
                  child: const Text('Send', style: TextStyle(color: Color(0xFFFFC857))),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    await _confirmSendRequest(chosen);
  }

  /// "Joined May 2026" from an ISO date, or null when unknown.
  static String? _joinedLabel(String? isoDate) {
    if (isoDate == null || isoDate.isEmpty) return null;
    final date = DateTime.tryParse(isoDate);
    if (date == null) return null;
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return 'Joined ${months[date.month - 1]} ${date.year}';
  }

  Widget _avatar(String username, {bool online = false}) {
    return Stack(
      children: [
        CircleAvatar(
          backgroundColor: const Color(0xFFFFC857).withOpacity(0.15),
          child: Text(
            username.trim().isEmpty ? "?" : username.trim()[0].toUpperCase(),
            style: const TextStyle(color: Color(0xFFFFC857), fontWeight: FontWeight.w800),
          ),
        ),
        if (online)
          Positioned(
            right: 0, bottom: 0,
            child: Container(
              width: 11, height: 11,
              decoration: BoxDecoration(
                color: const Color(0xFF00E5C4),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF111827), width: 2),
              ),
            ),
          ),
      ],
    );
  }

  Widget _sectionTitle(String title, int count) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Row(children: [
        Expanded(child: Text(title.toUpperCase(), style: const TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.w900, letterSpacing: 1.4))),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.07), borderRadius: BorderRadius.circular(20)),
          child: Text("$count", style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.bold)),
        ),
      ]),
    );
  }

  Widget _searchResultTile(AppState app, Map<String, dynamic> user) {
    final username = user["username"]?.toString() ?? "Player";
    final id = user["id"]?.toString() ?? username;
    final raw = user["relationship"];
    final relation = raw is Map ? Map<String, dynamic>.from(raw) : null;
    final status = relation?["status"]?.toString();
    final isRequester = relation?["isRequester"] == true;
    final friendId = relation?["friendId"]?.toString() ?? "";
    final busy = _busyKeys.contains("search:$id");
    Widget action;
    if (status == "accepted") {
      action = IconButton(
        tooltip: "Invite to party",
        onPressed: busy ? null : () { app.inviteToParty(id); Navigator.pop(context); },
        icon: const Icon(Icons.group_add_rounded, color: Color(0xFFD4A017)),
      );
    } else if (status == "pending" && !isRequester) {
      action = Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          tooltip: "Accept request",
          onPressed: busy || friendId.isEmpty ? null : () => _runAction("search:$id", () => app.acceptFriendRequest(friendId), "Friend request accepted"),
          icon: const Icon(Icons.check_circle_outline, color: Color(0xFF00E5C4)),
        ),
        IconButton(
          tooltip: "Decline request",
          onPressed: busy || friendId.isEmpty ? null : () => _runAction("search:$id", () => app.removeFriend(friendId), "Friend request declined"),
          icon: const Icon(Icons.close_rounded, color: Colors.white54),
        ),
      ]);
    } else if (status == "pending" && isRequester) {
      action = TextButton(
        onPressed: busy || friendId.isEmpty ? null : () => _runAction("search:$id", () => app.removeFriend(friendId), "Friend request cancelled"),
        child: Text(busy ? "…" : "Sent", style: const TextStyle(color: Colors.white54, fontSize: 12)),
      );
    } else {
      // PR-B (F9): the "Blocked" state is dead — no endpoint ever sets
      // it — so there is no Blocked action here any more. A legacy
      // blocked record falls through to Add, and the server answers
      // with a plain-words message if the relationship is blocked.
      // The request goes by user id (F2/F3): the row already shows the
      // exact player, so the request must target that account.
      action = ElevatedButton(
        onPressed: busy ? null : () => _runAction("search:$id", () => app.sendFriendRequest(username, userId: id), "Friend request sent"),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFFFC857).withOpacity(0.15),
          foregroundColor: const Color(0xFFFFC857),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        child: Text(busy ? "…" : "Add", style: const TextStyle(fontWeight: FontWeight.w800)),
      );
    }
    final subtitle = status == "accepted"
        ? (user["status"] == "online" ? "Friend • Online" : "Friend • Offline")
        : status == "pending"
            ? (isRequester ? "Request sent" : "Wants to be friends")
            : (user["status"] == "online" ? "Online • Player" : "Player");
    return ListTile(
      key: ValueKey("search-$id"),
      contentPadding: EdgeInsets.zero,
      leading: _avatar(username, online: user["status"] == "online"),
      title: Text(username, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      trailing: action,
    );
  }

  Widget _relationshipTile(AppState app, Map<String, dynamic> f) {
    final rawUser = f["user"];
    final user = rawUser is Map ? Map<String, dynamic>.from(rawUser) : <String, dynamic>{};
    final username = user["username"]?.toString() ?? "Unknown player";
    final id = user["id"]?.toString() ?? "";
    final friendId = f["id"]?.toString() ?? "";
    final status = f["status"]?.toString() ?? "pending";
    final isRequester = f["isRequester"] == true;
    final busy = _busyKeys.contains("friend:$friendId");
    final online = app.friendOnlineStatus[id] ?? (user["status"] == "online");
    Widget trailing;
    if (status == "pending" && !isRequester) {
      trailing = Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          tooltip: "Accept request",
          onPressed: busy ? null : () => _runAction("friend:$friendId", () => app.acceptFriendRequest(friendId), "Friend request accepted"),
          icon: const Icon(Icons.check_circle_outline, color: Color(0xFF00E5C4)),
        ),
        IconButton(
          tooltip: "Decline request",
          onPressed: busy ? null : () => _runAction("friend:$friendId", () => app.removeFriend(friendId), "Friend request declined"),
          icon: const Icon(Icons.close_rounded, color: Colors.white54),
        ),
      ]);
    } else if (status == "accepted") {
      trailing = Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          tooltip: "Invite to party",
          onPressed: id.isEmpty ? null : () { app.inviteToParty(id); Navigator.pop(context); },
          icon: const Icon(Icons.group_add_rounded, color: Color(0xFFD4A017)),
        ),
        IconButton(
          tooltip: "Remove friend",
          onPressed: busy ? null : () => _confirmRemove(friendId, username),
          icon: const Icon(Icons.person_remove_alt_1_rounded, color: Colors.white54),
        ),
      ]);
    } else {
      trailing = TextButton(
        onPressed: busy ? null : () => _runAction("friend:$friendId", () => app.removeFriend(friendId), isRequester ? "Friend request cancelled" : "Relationship removed"),
        child: Text(busy ? "…" : (isRequester ? "Cancel" : "Remove"), style: const TextStyle(color: Colors.white54)),
      );
    }
    final subtitle = status == "accepted"
        ? (online ? "Online" : user["status"]?.toString() == "in-match" ? "In a match" : "Offline")
        : status == "pending"
            ? (isRequester ? "Request sent • Waiting for response" : "Incoming friend request")
            : "Unavailable";
    return ListTile(
      key: ValueKey("friend-$friendId"),
      contentPadding: EdgeInsets.zero,
      leading: _avatar(username, online: online),
      title: Text(username, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      trailing: trailing,
    );
  }

  Future<void> _confirmRemove(String friendId, String username) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: ArenaColors.panel,
        title: const Text("Remove friend?", style: TextStyle(color: Colors.white)),
        content: Text("Remove $username from your friends list?", style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text("Keep friend")),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            child: const Text("Remove"),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _runAction("friend:$friendId", () => context.read<AppState>().removeFriend(friendId), "Friend removed");
    }
  }

  Widget _buildRequestCard(AppState app, Map<String, dynamic> f, {required bool incoming}) {
    final rawUser = f["user"];
    final user = rawUser is Map ? Map<String, dynamic>.from(rawUser) : <String, dynamic>{};
    final username = user["username"]?.toString() ?? "Unknown player";
    final id = user["id"]?.toString() ?? "";
    final friendId = f["id"]?.toString() ?? "";
    final online = app.friendOnlineStatus[id] ?? (user["status"] == "online");
    final busy = _busyKeys.contains("friend:$friendId");
    final accent = incoming ? ArenaColors.gold : ArenaColors.emerald;

    return Container(
      key: ValueKey("req-$friendId"),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: incoming ? 0.14 : 0.08),
            ArenaColors.panelLight.withValues(alpha: 0.92),
          ],
        ),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: accent.withValues(alpha: incoming ? 0.65 : 0.35), width: 1.2),
        ),
      ),
      child: Row(
        children: [
          _avatar(username, online: online),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ArenaText.ui(size: 14, weight: FontWeight.w700, color: ArenaColors.cream),
                ),
                const SizedBox(height: 2),
                Text(
                  incoming ? 'Wants to join your squad' : 'Pending reply…',
                  style: ArenaText.ui(size: 11, weight: FontWeight.w600, color: accent),
                ),
              ],
            ),
          ),
          if (incoming) ...[
            ElevatedButton(
              onPressed: busy || friendId.isEmpty
                  ? null
                  : () => _runAction("friend:$friendId", () => app.acceptFriendRequest(friendId), "Friend request accepted!"),
              style: ElevatedButton.styleFrom(
                backgroundColor: ArenaColors.emerald,
                foregroundColor: ArenaColors.ink,
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              child: Text(
                busy ? '…' : 'ACCEPT',
                style: ArenaText.display(size: 14, weight: FontWeight.w900, color: ArenaColors.ink, fontStyle: FontStyle.italic),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Decline',
              visualDensity: VisualDensity.compact,
              onPressed: busy || friendId.isEmpty
                  ? null
                  : () => _runAction("friend:$friendId", () => app.removeFriend(friendId), "Friend request declined"),
              icon: const Icon(Icons.close_rounded, color: ArenaColors.creamMuted, size: 19),
            ),
          ] else
            OutlinedButton(
              onPressed: busy || friendId.isEmpty
                  ? null
                  : () => _runAction("friend:$friendId", () => app.removeFriend(friendId), "Friend request cancelled"),
              style: OutlinedButton.styleFrom(
                foregroundColor: ArenaColors.creamMuted,
                side: BorderSide(color: ArenaColors.cream.withValues(alpha: 0.22)),
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              child: Text(busy ? '…' : 'CANCEL', style: ArenaText.ui(size: 11, weight: FontWeight.w700, color: ArenaColors.creamMuted)),
            ),
        ],
      ),
    );
  }

  Widget _buildTabPill({
    required int index,
    required String label,
    required int count,
    required Color accent,
    bool pulseDot = false,
  }) {
    final selected = _activeTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.18)
                : ArenaColors.panelLight.withValues(alpha: 0.5),
            border: Border(
              bottom: BorderSide(
                color: selected ? accent : ArenaColors.cream.withValues(alpha: 0.10),
                width: selected ? 2.5 : 1.0,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (pulseDot && count > 0) ...[
                _PulsingLiveDot(color: accent, size: 7),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ArenaText.display(
                    size: 15,
                    weight: FontWeight.w900,
                    letterSpacing: 0.9,
                    color: selected ? ArenaColors.cream : ArenaColors.creamMuted,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected ? accent : accent.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '$count',
                    style: ArenaText.ui(
                      size: 10,
                      weight: FontWeight.w800,
                      color: selected ? ArenaColors.ink : accent,
                      tabular: true,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final incoming = app.friends.where((f) => f["status"] == "pending" && f["isRequester"] != true).toList();
    final outgoing = app.friends.where((f) => f["status"] == "pending" && f["isRequester"] == true).toList();
    final accepted = app.friends.where((f) => f["status"] == "accepted").toList();
    // Sort online friends first for quick party invites
    accepted.sort((a, b) {
      final ua = a["user"] is Map ? a["user"] as Map : const {};
      final ub = b["user"] is Map ? b["user"] as Map : const {};
      final oa = (app.friendOnlineStatus[ua["id"]?.toString() ?? ""] ?? (ua["status"] == "online")) ? 1 : 0;
      final ob = (app.friendOnlineStatus[ub["id"]?.toString() ?? ""] ?? (ub["status"] == "online")) ? 1 : 0;
      return ob.compareTo(oa);
    });
    final query = widget.controller.text.trim();
    final showSearch = query.length >= 2;
    final requestCount = incoming.length + outgoing.length;

    return Container(
      decoration: ShapeDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ArenaColors.panelElevated, ArenaColors.inkSoft],
        ),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: ArenaColors.gold.withValues(alpha: 0.72),
            width: 1.8,
          ),
        ),
        shadows: [
          BoxShadow(
            color: ArenaColors.gold.withValues(alpha: 0.20),
            blurRadius: 32,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.82),
            blurRadius: 36,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 16,
            right: 16,
            child: Container(
              height: 2.5,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    ArenaColors.gold,
                    ArenaColors.emerald,
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              Row(
                children: [
                  const Icon(Icons.groups_rounded, color: ArenaColors.gold, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'SQUAD & REQUESTS',
                      style: ArenaText.display(
                        size: 26,
                        weight: FontWeight.w900,
                        letterSpacing: 1.2,
                        color: ArenaColors.cream,
                        fontStyle: FontStyle.italic,
                        height: 1.0,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      app.fetchFriends();
                      app.requestFriendStatuses();
                    },
                    icon: const Icon(Icons.refresh_rounded, color: ArenaColors.emerald, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: ArenaColors.creamMuted, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Animated 3-tab selector bar
              Row(
                children: [
                  _buildTabPill(
                    index: 0,
                    label: 'SQUAD',
                    count: accepted.length,
                    accent: ArenaColors.emerald,
                  ),
                  _buildTabPill(
                    index: 1,
                    label: 'REQUESTS',
                    count: requestCount,
                    accent: ArenaColors.gold,
                    pulseDot: incoming.isNotEmpty,
                  ),
                  _buildTabPill(
                    index: 2,
                    label: 'ADD FRIEND',
                    count: 0,
                    accent: ArenaColors.ruby,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (app.friendActionError != null) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    app.friendActionError!,
                    style: ArenaText.ui(size: 12, color: ArenaColors.danger),
                  ),
                ),
              ],
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.04),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: _activeTab == 0
                      ? ListView(
                          key: const ValueKey('tab-squad'),
                          children: [
                            if (app.friendsLoading && app.friends.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(24),
                                child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ArenaColors.emerald)),
                              )
                            else if (accepted.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 16),
                                child: Column(
                                  children: [
                                    Icon(Icons.group_add_rounded, size: 42, color: ArenaColors.emerald.withValues(alpha: 0.45)),
                                    const SizedBox(height: 10),
                                    Text(
                                      'YOUR SQUAD IS EMPTY',
                                      style: ArenaText.display(size: 20, weight: FontWeight.w900, color: ArenaColors.cream, fontStyle: FontStyle.italic),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Search players in Add Friend to send a request and team up for Ranked 2v2.',
                                      textAlign: TextAlign.center,
                                      style: ArenaText.ui(size: 12, color: ArenaColors.creamMuted),
                                    ),
                                    const SizedBox(height: 16),
                                    SizedBox(
                                      width: 200,
                                      child: RoyalGoldButton(
                                        label: 'Find Friends',
                                        icon: Icons.search_rounded,
                                        height: 42,
                                        onTap: () => setState(() => _activeTab = 2),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              ...accepted.map((friend) => _relationshipTile(app, friend)),
                          ],
                        )
                      : _activeTab == 1
                          ? ListView(
                              key: const ValueKey('tab-requests'),
                                  children: [
                                _sectionTitle("Incoming requests", incoming.length),
                                if (incoming.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    child: Text(
                                      'No incoming friend requests right now.',
                                      style: ArenaText.ui(size: 12, color: ArenaColors.creamMuted),
                                    ),
                                  )
                                else
                                  ...incoming.map((f) => _buildRequestCard(app, f, incoming: true)),
                                _sectionTitle("Sent requests", outgoing.length),
                                if (outgoing.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    child: Text(
                                      'No pending sent requests.',
                                      style: ArenaText.ui(size: 12, color: ArenaColors.creamMuted),
                                    ),
                                  )
                                else
                                  ...outgoing.map((f) => _buildRequestCard(app, f, incoming: false)),
                                const SizedBox(height: 16),
                              ],
                            )
                          : ListView(
                              key: const ValueKey('tab-add'),
                                  children: [
                                if (app.isGuest) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                    decoration: ShapeDecoration(
                                      color: ArenaColors.gold.withValues(alpha: 0.10),
                                      shape: BeveledRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        side: BorderSide(color: ArenaColors.gold.withValues(alpha: 0.40)),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Guest tag: ${app.username ?? 'Guest'} — share it so friends can add you!',
                                            style: ArenaText.ui(size: 11.5, color: ArenaColors.champagne),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Copy my username',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () {
                                            final name = app.username ?? '';
                                            if (name.isEmpty) return;
                                            Clipboard.setData(ClipboardData(text: name));
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('Username copied — share it with your friend so they can find you')),
                                            );
                                          },
                                          icon: const Icon(Icons.copy_rounded, color: ArenaColors.gold, size: 17),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                TextField(
                                  controller: widget.controller,
                                  textCapitalization: TextCapitalization.none,
                                  autocorrect: false,
                                  onChanged: _onSearchChanged,
                                  onSubmitted: (value) => context.read<AppState>().searchFriends(value),
                                  decoration: InputDecoration(
                                    hintText: "Search exact username (min 2 chars)",
                                    prefixIcon: const Icon(Icons.search_rounded, color: ArenaColors.emerald),
                                    suffixIcon: query.isEmpty
                                        ? null
                                        : IconButton(
                                            tooltip: "Clear search",
                                            icon: const Icon(Icons.close_rounded, color: ArenaColors.creamMuted),
                                            onPressed: () {
                                              widget.controller.clear();
                                              _onSearchChanged("");
                                              setState(() {});
                                            },
                                          ),
                                  ),
                                  style: ArenaText.ui(color: ArenaColors.cream, weight: FontWeight.w600),
                                ),
                                const SizedBox(height: 10),
                                RoyalGoldButton(
                                  label: _lookingUp ? 'Looking up…' : 'Send friend request',
                                  icon: Icons.person_add_alt_1_rounded,
                                  height: 46,
                                  onTap: widget.controller.text.trim().length < 2 || _lookingUp
                                      ? null
                                      : _sendDirectRequest,
                                ),
                                if (_directAddError != null) ...[
                                  const SizedBox(height: 6),
                                  Text(_directAddError!, style: ArenaText.ui(size: 12, color: ArenaColors.danger)),
                                ],
                                if (showSearch) ...[
                                  _sectionTitle("Players", app.friendSearchResults.length),
                                  if (app.friendSearchLoading)
                                    const Padding(
                                      padding: EdgeInsets.all(18),
                                      child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ArenaColors.emerald)),
                                    ),
                                  if (!app.friendSearchLoading && app.friendSearchError != null)
                                    Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Text(app.friendSearchError!, style: ArenaText.ui(color: ArenaColors.danger)),
                                    ),
                                  if (!app.friendSearchLoading && app.friendSearchError == null && app.friendSearchResults.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Text(
                                        "No players found. Check the spelling and try again.",
                                        style: ArenaText.ui(size: 12, color: ArenaColors.creamMuted),
                                      ),
                                    ),
                                  ...app.friendSearchResults.map((user) => _searchResultTile(app, user)),
                                ] else
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 20),
                                    child: Text(
                                      'Type a friend’s username above to search or send a direct friend request.',
                                      textAlign: TextAlign.center,
                                      style: ArenaText.ui(size: 12, color: ArenaColors.creamMuted),
                                    ),
                                  ),
                              ],
                            ),
                ),
              ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Friends Panel — visible in the lobby body (mockup), not only behind a
// small top-bar icon. This is why "friend list add n remove" looked
// broken: the only entry point was a tiny icon, and the sheet it opened
// gave no feedback when a guest's friends lived only in one browser.
// The panel lists accepted friends with a Remove button each, an Add
// button that opens the sheet, and a plain-words guest note.
// ═══════════════════════════════════════════════════════════════════════════════

class _FriendsPanel extends StatelessWidget {
  const _FriendsPanel({
    required this.app,
    required this.onAdd,
    required this.onRemove,
    required this.onRemovePick,
  });

  final AppState app;
  final VoidCallback onAdd;
  final void Function(String friendId, String username) onRemove;
  final VoidCallback onRemovePick;

  @override
  Widget build(BuildContext context) {
    final accepted = app.friends.where((f) => f["status"] == "accepted").toList();
    final incoming = app.friends.where((f) => f["status"] == "pending" && f["isRequester"] != true).toList();
    final outgoing = app.friends.where((f) => f["status"] == "pending" && f["isRequester"] == true).toList();
    final onlineCount = accepted.where((f) {
      final user = f["user"];
      final id = user is Map ? user["id"]?.toString() ?? "" : "";
      return app.friendOnlineStatus[id] ?? (user is Map && user["status"] == "online");
    }).length;
    final pendingTotal = incoming.length + outgoing.length;

    return RoyalPanel(
      borderRadius: 12,
      accentColor: incoming.isNotEmpty ? ArenaColors.gold : ArenaColors.emerald,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.groups_rounded, color: ArenaColors.gold, size: 20),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'SQUAD',
                  style: ArenaText.display(
                    size: 20,
                    weight: FontWeight.w900,
                    letterSpacing: 1.0,
                    color: ArenaColors.cream,
                    fontStyle: FontStyle.italic,
                    height: 1.0,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: ArenaColors.emerald.withValues(alpha: 0.14),
                  border: Border.all(color: ArenaColors.emerald.withValues(alpha: 0.45)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PulsingLiveDot(color: onlineCount > 0 ? ArenaColors.emerald : ArenaColors.creamMuted, size: 6.5),
                    const SizedBox(width: 5),
                    Text(
                      '$onlineCount ON',
                      style: ArenaText.ui(
                        size: 10,
                        weight: FontWeight.w700,
                        color: onlineCount > 0 ? ArenaColors.emerald : ArenaColors.creamMuted,
                        tabular: true,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Inline incoming friend requests right in the lobby panel!
          if (incoming.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: ArenaColors.gold.withValues(alpha: 0.12),
                border: Border.all(color: ArenaColors.gold.withValues(alpha: 0.60), width: 1.1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const _PulsingLiveDot(color: ArenaColors.gold, size: 7),
                      const SizedBox(width: 6),
                      Text(
                        '${incoming.length} NEW REQUEST${incoming.length == 1 ? '' : 'S'}',
                        style: ArenaText.display(
                          size: 14,
                          weight: FontWeight.w900,
                          color: ArenaColors.goldHighlight,
                          letterSpacing: 0.8,
                          fontStyle: FontStyle.italic,
                          height: 1.0,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ...incoming.take(2).map((req) {
                    final rawUser = req['user'];
                    final user = rawUser is Map ? Map<String, dynamic>.from(rawUser) : <String, dynamic>{};
                    final uname = user['username']?.toString() ?? 'Player';
                    final fid = req['id']?.toString() ?? '';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              uname,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ArenaText.ui(size: 12.5, weight: FontWeight.w700, color: ArenaColors.cream),
                            ),
                          ),
                          InkWell(
                            onTap: fid.isEmpty
                                ? null
                                : () async {
                                    final ok = await app.acceptFriendRequest(fid);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(ok ? 'Added $uname!' : (app.friendActionError ?? 'Could not accept'))),
                                      );
                                    }
                                  },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              color: ArenaColors.emerald,
                              child: const Icon(Icons.check_rounded, size: 15, color: ArenaColors.ink),
                            ),
                          ),
                          const SizedBox(width: 5),
                          InkWell(
                            onTap: fid.isEmpty
                                ? null
                                : () async {
                                    final ok = await app.removeFriend(fid);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(ok ? 'Request declined' : (app.friendActionError ?? 'Could not decline'))),
                                      );
                                    }
                                  },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              color: ArenaColors.panelElevated,
                              child: const Icon(Icons.close_rounded, size: 15, color: ArenaColors.creamMuted),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ] else if (outgoing.isNotEmpty) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: onAdd,
              child: Text(
                '${outgoing.length} sent request${outgoing.length == 1 ? '' : 's'} pending · tap to view',
                style: ArenaText.ui(size: 11, weight: FontWeight.w600, color: ArenaColors.goldSoft),
              ),
            ),
          ],
          if (app.isGuest) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Tag: ${app.username ?? 'Guest'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ArenaText.ui(size: 11, color: ArenaColors.creamMuted),
                  ),
                ),
                InkWell(
                  onTap: () {
                    final name = app.username ?? '';
                    if (name.isEmpty) return;
                    Clipboard.setData(ClipboardData(text: name));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Username copied — share it with your friend so they can find you')),
                    );
                  },
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.copy_rounded, color: ArenaColors.goldSoft, size: 15),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          if (app.friendsLoading && app.friends.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: ArenaColors.gold)),
              ),
            )
          else if (accepted.isEmpty && incoming.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No squadmates yet. Send or accept friend requests to team up!',
                style: ArenaText.ui(size: 11.5, color: ArenaColors.creamMuted, height: 1.35),
              ),
            )
          else
            ...accepted.take(4).map((f) {
              final rawUser = f["user"];
              final user = rawUser is Map ? Map<String, dynamic>.from(rawUser) : <String, dynamic>{};
              final username = user["username"]?.toString() ?? "Unknown player";
              final id = user["id"]?.toString() ?? "";
              final friendId = f["id"]?.toString() ?? "";
              final online = app.friendOnlineStatus[id] ?? (user["status"] == "online");
              final inParty = app.party != null && app.party!.any((p) => p['userId'] == id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  children: [
                    Stack(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: ShapeDecoration(
                            color: ArenaColors.gold.withValues(alpha: 0.14),
                            shape: BeveledRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                              side: BorderSide(color: (online ? ArenaColors.emerald : ArenaColors.gold).withValues(alpha: 0.55)),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            username.isEmpty ? "?" : username[0].toUpperCase(),
                            style: ArenaText.display(size: 16, weight: FontWeight.w900, color: ArenaColors.goldSoft),
                          ),
                        ),
                        if (online)
                          const Positioned(
                            right: -1,
                            bottom: -1,
                            child: _PulsingLiveDot(color: ArenaColors.emerald, size: 8),
                          ),
                      ],
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            username,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ArenaText.ui(size: 12.5, weight: FontWeight.w700, color: ArenaColors.cream),
                          ),
                          Text(
                            online ? 'ONLINE' : 'OFFLINE',
                            style: ArenaText.ui(
                              size: 9.5,
                              weight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: online ? ArenaColors.emerald : ArenaColors.creamMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (inParty)
                      Container(
                        margin: const EdgeInsets.only(right: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        color: ArenaColors.emerald.withValues(alpha: 0.2),
                        child: Text('DUO', style: ArenaText.ui(size: 9, weight: FontWeight.w800, color: ArenaColors.emerald)),
                      )
                    else if (online && (app.party == null || app.party!.length < 2))
                      IconButton(
                        tooltip: 'Invite to party (Ranked duo)',
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          app.inviteToParty(id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Party invite sent to $username!')),
                          );
                        },
                        icon: const Icon(Icons.group_add_rounded, color: ArenaColors.gold, size: 17),
                      ),
                    IconButton(
                      tooltip: 'Remove friend',
                      visualDensity: VisualDensity.compact,
                      onPressed: friendId.isEmpty ? null : () => onRemove(friendId, username),
                      icon: const Icon(Icons.person_remove_alt_1_rounded, color: ArenaColors.creamMuted, size: 16),
                    ),
                  ],
                ),
              );
            }),
          if (accepted.length > 4)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '+ ${accepted.length - 4} more squadmates',
                style: ArenaText.ui(size: 10.5, color: ArenaColors.creamMuted),
              ),
            ),
          const SizedBox(height: 10),
          RoyalGoldButton(
            label: pendingTotal > 0 ? 'Add / Requests ($pendingTotal)' : 'Add / Requests',
            icon: Icons.person_add_alt_1_rounded,
            onTap: onAdd,
            height: 42,
          ),
          const SizedBox(height: 8),
          RoyalGoldButton(
            label: 'Remove Friend',
            icon: Icons.person_remove_alt_1_rounded,
            onTap: onRemovePick,
            primary: false,
            height: 40,
          ),
        ],
      ),
    );
  }
}

/// High-visibility Squad & Friend Requests quick bar near the top of mobile &
/// tablet lobby so friends & incoming requests are NEVER buried down below.
class _SquadQuickBar extends StatelessWidget {
  const _SquadQuickBar({
    required this.app,
    required this.onOpenHub,
  });

  final AppState app;
  final VoidCallback onOpenHub;

  @override
  Widget build(BuildContext context) {
    final accepted = app.friends.where((f) => f["status"] == "accepted").toList();
    final incoming = app.friends
        .where((f) => f["status"] == "pending" && f["isRequester"] != true)
        .toList();
    final onlineCount = accepted.where((f) {
      final user = f["user"];
      final id = user is Map ? user["id"]?.toString() ?? "" : "";
      return app.friendOnlineStatus[id] ??
          (user is Map && user["status"] == "online");
    }).length;
    final hasRequests = incoming.isNotEmpty;
    final accent = hasRequests ? ArenaColors.gold : ArenaColors.emerald;

    return GestureDetector(
      onTap: onOpenHub,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: ShapeDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: hasRequests ? 0.22 : 0.14),
              ArenaColors.panel.withValues(alpha: 0.94),
            ],
          ),
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: accent.withValues(alpha: hasRequests ? 0.85 : 0.55),
              width: 1.4,
            ),
          ),
          shadows: [
            BoxShadow(
              color: accent.withValues(alpha: hasRequests ? 0.25 : 0.12),
              blurRadius: 14,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: ShapeDecoration(
                color: accent.withValues(alpha: 0.20),
                shape: BeveledRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                  side: BorderSide(color: accent, width: 1.2),
                ),
              ),
              alignment: Alignment.center,
              child: Icon(
                hasRequests ? Icons.mark_email_unread_rounded : Icons.groups_rounded,
                color: accent,
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      _PulsingLiveDot(
                        color: hasRequests
                            ? ArenaColors.gold
                            : (onlineCount > 0
                                ? ArenaColors.emerald
                                : ArenaColors.creamMuted),
                        size: 7,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          hasRequests
                              ? '${incoming.length} FRIEND REQUEST${incoming.length == 1 ? '' : 'S'}'
                              : 'SQUAD & FRIENDS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ArenaText.display(
                            size: 17,
                            weight: FontWeight.w900,
                            letterSpacing: 0.9,
                            color: hasRequests
                                ? ArenaColors.goldHighlight
                                : ArenaColors.cream,
                            fontStyle: FontStyle.italic,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasRequests
                        ? 'Tap to accept or decline now'
                        : '${accepted.length} friends · $onlineCount online · Tap to add',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ArenaText.ui(
                      size: 11,
                      weight: FontWeight.w600,
                      color: hasRequests
                          ? ArenaColors.champagne
                          : ArenaColors.creamMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Transform(
              transform: Matrix4.skewX(-0.18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                color: accent,
                child: Transform(
                  transform: Matrix4.skewX(0.18),
                  child: Text(
                    hasRequests ? 'VIEW' : 'ADD',
                    style: ArenaText.display(
                      size: 15,
                      weight: FontWeight.w900,
                      color: ArenaColors.ink,
                      letterSpacing: 0.9,
                      fontStyle: FontStyle.italic,
                      height: 1.0,
                    ),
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

/// Pulsing live esports status indicator dot for online friends & incoming requests.
class _PulsingLiveDot extends StatefulWidget {
  const _PulsingLiveDot({required this.color, this.size = 8});
  final Color color;
  final double size;

  @override
  State<_PulsingLiveDot> createState() => _PulsingLiveDotState();
}

class _PulsingLiveDotState extends State<_PulsingLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final v = Curves.easeInOut.transform(_ctrl.value);
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.45 + 0.45 * v),
                blurRadius: 4 + 6 * v,
                spreadRadius: 0.5 + 1.5 * v,
              ),
            ],
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Glass Container Component
// ═══════════════════════════════════════════════════════════════════════════════

class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.borderRadius = 14.0,
    this.backgroundColor,
    this.padding,
    this.border,
  });

  final Widget child;
  final double borderRadius;
  final Color? backgroundColor;
  final EdgeInsetsGeometry? padding;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: backgroundColor ?? Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(borderRadius),
            border: border ?? Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: child,
        ),
      ),
    );
  }
}

// ── Round gold mode chip (sits on the lobby table rim) ──────────────────
class _ModeChip extends StatefulWidget {
  const _ModeChip({
    required this.label,
    required this.sublabel,
    required this.icon,
    required this.color,
    required this.diameter,
    required this.onTap,
  });

  final String label;
  final String sublabel;
  final IconData icon;
  final Color color;
  final double diameter;
  final VoidCallback onTap;

  @override
  State<_ModeChip> createState() => _ModeChipState();
}

class _ModeChipState extends State<_ModeChip> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      cursor: SystemMouseCursors.click,
      child: AnimatedScale(
        scale: _hovering ? 1.06 : 1.0,
        duration: const Duration(milliseconds: 150),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.onTap,
            child: Container(
              width: widget.diameter,
              height: widget.diameter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    widget.color,
                    widget.color.withOpacity(0.75),
                  ],
                ),
                border: Border.all(color: const Color(0xFF3A2410), width: 3),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.55), blurRadius: 14, offset: const Offset(0, 5)),
                  BoxShadow(color: widget.color.withOpacity(0.35), blurRadius: 18, offset: const Offset(0, 2)),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.icon, size: 26, color: const Color(0xFF2A1A0A)),
                  const SizedBox(height: 3),
                  Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF2A1A0A),
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.sublabel,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF2A1A0A).withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sleek horizontal Operator Rank strip (replaces tall left column so the
/// fanned 3-poster hand owns the entire viewport).
class _OperatorRankStrip extends StatelessWidget {
  const _OperatorRankStrip({
    required this.username,
    required this.rankInfo,
    required this.onViewTiers,
    required this.onViewReplays,
    this.compact = false,
  });

  final String? username;
  final RankInfo rankInfo;
  final VoidCallback onViewTiers;
  final VoidCallback onViewReplays;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tierColor = rankInfo.color;
    final progress = rankInfo.progressInTier.clamp(0.0, 1.0);

    return Container(
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(ArenaColors.panelElevated, tierColor, 0.16)!,
            ArenaColors.panel.withValues(alpha: 0.96),
            Color.lerp(ArenaColors.inkSoft, ArenaColors.emerald, 0.08)!,
          ],
        ),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: tierColor.withValues(alpha: 0.62), width: 1.4),
        ),
        shadows: [
          BoxShadow(
            color: tierColor.withValues(alpha: 0.18),
            blurRadius: 22,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.68),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipPath(
        clipper: ShapeBorderClipper(
          shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Stack(
          children: [
            // Diagonal top accent slash
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 2.5,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      tierColor,
                      ArenaColors.gold.withValues(alpha: 0.75),
                      ArenaColors.emerald.withValues(alpha: 0.65),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Subtle oversized background watermark so the banner feels rich & designed
            if (!compact)
              Positioned(
                right: 260,
                top: -16,
                child: IgnorePointer(
                  child: Text(
                    rankInfo.displayName.toUpperCase(),
                    style: ArenaText.display(
                      size: 86,
                      weight: FontWeight.w900,
                      color: tierColor.withValues(alpha: 0.06),
                      letterSpacing: 3.0,
                      height: 1.0,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 12 : 16,
                vertical: compact ? 10 : 12,
              ),
              child: Row(
                children: [
                  // Glowing beveled Tier Emblem
                  Container(
                    width: compact ? 42 : 52,
                    height: compact ? 42 : 52,
                    decoration: ShapeDecoration(
                      color: ArenaColors.ink,
                      shape: BeveledRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                        side: BorderSide(color: tierColor, width: 1.8),
                      ),
                      shadows: [
                        BoxShadow(
                          color: tierColor.withValues(alpha: 0.45),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ClipPath(
                      clipper: ShapeBorderClipper(
                        shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(9)),
                      ),
                      child: Image.asset(
                        rankInfo.icon,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.military_tech_rounded,
                          color: tierColor,
                          size: compact ? 24 : 28,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Player Identity
                  Expanded(
                    flex: compact ? 3 : 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Text(
                            (username ?? 'Guest Player').toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ArenaText.display(
                              size: compact ? 20 : 25,
                              weight: FontWeight.w900,
                              color: ArenaColors.cream,
                              letterSpacing: 1.0,
                              height: 0.96,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: tierColor.withValues(alpha: 0.18),
                                border: Border.all(color: tierColor.withValues(alpha: 0.6)),
                              ),
                              child: Text(
                                rankInfo.displayName.toUpperCase(),
                                style: ArenaText.ui(
                                  size: 9.5,
                                  weight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: tierColor,
                                  height: 1.0,
                                ),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                '${rankInfo.mmr} MMR${compact ? " · ${rankInfo.winRate}" : ""}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ArenaText.ui(
                                  size: compact ? 10.5 : 11.5,
                                  weight: FontWeight.w700,
                                  color: ArenaColors.creamMuted,
                                  tabular: true,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 18),
                    // Center glowing MMR progress track
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                color: ArenaColors.cream.withValues(alpha: 0.08),
                                child: Text(
                                  rankInfo.seasonDisplay.toUpperCase(),
                                  style: ArenaText.ui(
                                    size: 9.5,
                                    weight: FontWeight.w700,
                                    letterSpacing: 0.8,
                                    color: ArenaColors.creamMuted,
                                    height: 1.0,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${rankInfo.mmr} / ${rankInfo.nextTierMmr} MMR',
                                style: ArenaText.ui(
                                  size: 10.5,
                                  weight: FontWeight.w800,
                                  color: ArenaColors.goldHighlight,
                                  tabular: true,
                                  height: 1.0,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Transform(
                            transform: Matrix4.skewX(-0.24),
                            child: Container(
                              height: 9,
                              decoration: BoxDecoration(
                                color: ArenaColors.ink.withValues(alpha: 0.72),
                                border: Border.all(color: ArenaColors.cream.withValues(alpha: 0.14)),
                              ),
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: progress.clamp(0.03, 1.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [tierColor, ArenaColors.gold, ArenaColors.emerald],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: tierColor.withValues(alpha: 0.55),
                                        blurRadius: 10,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 20),
                    // Framed stat chips
                    _StatBoxTile(label: 'W', value: '${rankInfo.wins}', color: ArenaColors.emerald),
                    const SizedBox(width: 7),
                    _StatBoxTile(label: 'L', value: '${rankInfo.losses}', color: ArenaColors.ruby),
                    const SizedBox(width: 7),
                    _StatBoxTile(label: 'WR', value: rankInfo.winRate, color: ArenaColors.goldSoft),
                    const SizedBox(width: 14),
                    // Sharp accented icon action buttons
                    _RankBannerAction(
                      label: 'TIERS',
                      icon: Icons.leaderboard_rounded,
                      accent: ArenaColors.gold,
                      onTap: onViewTiers,
                    ),
                    const SizedBox(width: 8),
                    _RankBannerAction(
                      label: 'REPLAYS',
                      icon: Icons.history_rounded,
                      accent: ArenaColors.emerald,
                      onTap: onViewReplays,
                    ),
                  ] else ...[
                    IconButton(
                      tooltip: 'Tier List',
                      visualDensity: VisualDensity.compact,
                      onPressed: onViewTiers,
                      icon: const Icon(Icons.leaderboard_rounded,
                          size: 20, color: ArenaColors.goldSoft),
                    ),
                    IconButton(
                      tooltip: 'Replays',
                      visualDensity: VisualDensity.compact,
                      onPressed: onViewReplays,
                      icon: const Icon(Icons.history_rounded,
                          size: 20, color: ArenaColors.emerald),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatBoxTile extends StatelessWidget {
  const _StatBoxTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 44),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: 0.10),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: color.withValues(alpha: 0.42), width: 1.0),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: ArenaText.display(
              size: 18,
              weight: FontWeight.w900,
              color: color,
              height: 0.92,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: ArenaText.ui(
              size: 9,
              weight: FontWeight.w700,
              color: ArenaColors.creamMuted,
              letterSpacing: 0.8,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _RankBannerAction extends StatefulWidget {
  const _RankBannerAction({
    required this.label,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  State<_RankBannerAction> createState() => _RankBannerActionState();
}

class _RankBannerActionState extends State<_RankBannerAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: ShapeDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _hovered
                  ? [widget.accent, widget.accent.withValues(alpha: 0.82)]
                  : [
                      widget.accent.withValues(alpha: 0.20),
                      ArenaColors.ink.withValues(alpha: 0.72),
                    ],
            ),
            shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(7),
              side: BorderSide(color: widget.accent, width: 1.3),
            ),
            shadows: _hovered
                ? [BoxShadow(color: widget.accent.withValues(alpha: 0.45), blurRadius: 14)]
                : const [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.icon,
                size: 15,
                color: _hovered ? ArenaColors.ink : widget.accent,
              ),
              const SizedBox(width: 5),
              Text(
                widget.label,
                style: ArenaText.display(
                  size: 14,
                  weight: FontWeight.w900,
                  letterSpacing: 0.9,
                  color: _hovered ? ArenaColors.ink : ArenaColors.cream,
                  fontStyle: FontStyle.italic,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TacticalIconTile extends StatefulWidget {
  const _TacticalIconTile({
    required this.tooltip,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  State<_TacticalIconTile> createState() => _TacticalIconTileState();
}

class _TacticalIconTileState extends State<_TacticalIconTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 38,
            height: 38,
            transform: Matrix4.translationValues(0, _hovered ? -2 : 0, 0),
            decoration: ShapeDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _hovered
                    ? [widget.accent.withValues(alpha: 0.28), ArenaColors.panelElevated]
                    : [ArenaColors.panelElevated.withValues(alpha: 0.9), ArenaColors.panel.withValues(alpha: 0.92)],
              ),
              shape: BeveledRectangleBorder(
                borderRadius: BorderRadius.circular(7),
                side: BorderSide(
                  color: _hovered ? widget.accent : widget.accent.withValues(alpha: 0.32),
                  width: _hovered ? 1.5 : 1.1,
                ),
              ),
              shadows: _hovered
                  ? [BoxShadow(color: widget.accent.withValues(alpha: 0.38), blurRadius: 12)]
                  : const [],
            ),
            alignment: Alignment.center,
            child: Icon(widget.icon, size: 19, color: widget.accent),
          ),
        ),
      ),
    );
  }
}

class _OperatorTagButton extends StatefulWidget {
  const _OperatorTagButton({
    required this.username,
    required this.compact,
    required this.onTap,
  });

  final String username;
  final bool compact;
  final VoidCallback onTap;

  @override
  State<_OperatorTagButton> createState() => _OperatorTagButtonState();
}

class _OperatorTagButtonState extends State<_OperatorTagButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 38,
          padding: EdgeInsets.only(
            left: 5,
            right: widget.compact ? 5 : 12,
          ),
          decoration: ShapeDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _hovered
                  ? [ArenaColors.gold.withValues(alpha: 0.24), ArenaColors.panelElevated]
                  : [ArenaColors.panelElevated.withValues(alpha: 0.94), ArenaColors.inkSoft.withValues(alpha: 0.96)],
            ),
            shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                color: _hovered ? ArenaColors.goldHighlight : ArenaColors.gold.withValues(alpha: 0.65),
                width: 1.4,
              ),
            ),
            shadows: [
              if (_hovered)
                BoxShadow(color: ArenaColors.gold.withValues(alpha: 0.35), blurRadius: 14),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  ValueListenableBuilder<String>(
                    valueListenable: AvatarService.instance.selectedId,
                    builder: (_, id, __) {
                      final preset = AvatarCatalog.byId(id);
                      return Container(
                        width: 28,
                        height: 28,
                        decoration: ShapeDecoration(
                          color: ArenaColors.ink,
                          shape: BeveledRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                            side: BorderSide(color: preset.accent, width: 1.2),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: ArenaAvatarArt(
                          preset: preset,
                          size: 26,
                          circular: false,
                        ),
                      );
                    },
                  ),
                  const Positioned(
                    right: -2,
                    bottom: -2,
                    child: _PulsingLiveDot(color: ArenaColors.emerald, size: 7.5),
                  ),
                ],
              ),
              if (!widget.compact) ...[
                const SizedBox(width: 9),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 100),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Text(
                      widget.username.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ArenaText.display(
                        size: 16,
                        weight: FontWeight.w900,
                        letterSpacing: 0.8,
                        color: ArenaColors.cream,
                        fontStyle: FontStyle.italic,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// High-Energy Esports Card Arena centerpiece: oversized fanned 3-poster hand
/// on desktop/tablet, full-impact angled poster stack on mobile.
class _EsportsPosterHand extends StatelessWidget {
  const _EsportsPosterHand({
    required this.floatAnim,
    required this.isWide,
    required this.compact,
    required this.roomPanelOpen,
    required this.onPlayRanked,
    required this.onPlayBots,
    required this.onToggleRoom,
  });

  final Animation<double> floatAnim;
  final bool isWide;
  final bool compact;
  final bool roomPanelOpen;
  final VoidCallback onPlayRanked;
  final VoidCallback onPlayBots;
  final VoidCallback onToggleRoom;

  @override
  Widget build(BuildContext context) {
    if (isWide) {
      final posterH = compact ? 330.0 : 382.0;
      return SizedBox(
        height: posterH + 40,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Left fanned poster: Bot Combat (Electric Teal) — zero overlap
              Expanded(
                flex: 10,
                child: Padding(
                  padding: const EdgeInsets.only(top: 22),
                  child: _EsportsPosterCard(
                    width: double.infinity,
                    height: posterH - 26,
                    imageAsset: ArenaAssets.posterBots,
                    accent: ArenaColors.emerald,
                    tag: 'SOLO AI',
                    title: 'BOT COMBAT',
                    subtitle: 'Instant 2v2 vs hard AI',
                    ctaLabel: 'DEPLOY',
                    baseAngle: -0.036,
                    onTap: onPlayBots,
                  ),
                ),
              ),
              const SizedBox(width: 18),
              // Center elevated hero poster: Ranked 2v2 (Fiery Amber)
              Expanded(
                flex: 12,
                child: AnimatedBuilder(
                  animation: floatAnim,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, floatAnim.value * 0.65 - 6),
                    child: child,
                  ),
                  child: _EsportsPosterCard(
                    width: double.infinity,
                    height: posterH,
                    imageAsset: ArenaAssets.posterRanked,
                    accent: ArenaColors.gold,
                    tag: 'COMPETITIVE 2V2 · +25 MMR',
                    title: 'RANKED ARENA',
                    subtitle: 'Capture the four tens across 13 tricks',
                    ctaLabel: 'PLAY RANKED',
                    baseAngle: 0.0,
                    hero: true,
                    onTap: onPlayRanked,
                  ),
                ),
              ),
              const SizedBox(width: 18),
              // Right fanned poster: Custom Salon (Impact Crimson) — zero overlap
              Expanded(
                flex: 10,
                child: Padding(
                  padding: const EdgeInsets.only(top: 22),
                  child: _EsportsPosterCard(
                    width: double.infinity,
                    height: posterH - 26,
                    imageAsset: ArenaAssets.posterSalon,
                    accent: ArenaColors.ruby,
                    tag: 'PRIVATE CODE',
                    title: 'CUSTOM SALON',
                    subtitle: roomPanelOpen
                        ? 'Hide room code deck'
                        : 'Host squad or join by code',
                    ctaLabel: roomPanelOpen ? 'CLOSE' : 'HOST / JOIN',
                    baseAngle: 0.036,
                    active: roomPanelOpen,
                    onTap: onToggleRoom,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Mobile vertical impact layout: huge Ranked poster above the fold
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _EsportsPosterCard(
          width: double.infinity,
          height: 238,
          imageAsset: ArenaAssets.posterRanked,
          accent: ArenaColors.gold,
          tag: 'COMPETITIVE 2V2 · +25 MMR',
          title: 'RANKED ARENA',
          subtitle: 'Capture the four tens · 13 fast tricks',
          ctaLabel: 'PLAY RANKED',
          baseAngle: 0.0,
          hero: true,
          landscape: true,
          onTap: onPlayRanked,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final botTile = _EsportsPosterCard(
              width: double.infinity,
              height: 162,
              imageAsset: ArenaAssets.posterBots,
              accent: ArenaColors.emerald,
              tag: 'SOLO AI',
              title: 'BOT COMBAT',
              subtitle: 'Instant hard AI',
              ctaLabel: 'PLAY',
              baseAngle: 0.0,
              onTap: onPlayBots,
            );
            final salonTile = _EsportsPosterCard(
              width: double.infinity,
              height: 162,
              imageAsset: ArenaAssets.posterSalon,
              accent: ArenaColors.ruby,
              tag: 'PRIVATE',
              title: 'CUSTOM SALON',
              subtitle: roomPanelOpen ? 'Hide panel' : 'Room code',
              ctaLabel: roomPanelOpen ? 'HIDE' : 'OPEN',
              baseAngle: 0.0,
              active: roomPanelOpen,
              onTap: onToggleRoom,
            );
            if (box.maxWidth < 340) {
              return Column(
                children: [botTile, const SizedBox(height: 10), salonTile],
              );
            }
            return Row(
              children: [
                Expanded(child: botTile),
                const SizedBox(width: 12),
                Expanded(child: salonTile),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _EsportsPosterCard extends StatefulWidget {
  const _EsportsPosterCard({
    required this.width,
    required this.height,
    required this.imageAsset,
    required this.accent,
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.baseAngle,
    required this.onTap,
    this.hero = false,
    this.active = false,
    this.landscape = false,
  });

  final double width;
  final double height;
  final String imageAsset;
  final Color accent;
  final String tag;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final double baseAngle;
  final VoidCallback onTap;
  final bool hero;
  final bool active;
  final bool landscape;

  @override
  State<_EsportsPosterCard> createState() => _EsportsPosterCardState();
}

class _EsportsPosterCardState extends State<_EsportsPosterCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final lit = _hovered || widget.active || widget.hero;
    final angle = (_hovered || _pressed) ? 0.0 : widget.baseAngle;
    final liftY = _pressed ? 2.0 : (_hovered ? -18.0 : 0.0);
    final scale = _pressed ? 0.965 : (_hovered ? 1.04 : 1.0);
    final bevel = widget.hero ? 16.0 : 12.0;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          AudioService.instance.playButtonTap();
          AudioService.instance.hapticSelection();
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: Duration(milliseconds: _pressed ? 70 : 240),
          curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
          transformAlignment: Alignment.center,
          transform: Matrix4.identity()
            ..translate(0.0, liftY)
            ..rotateZ(angle)
            ..scale(scale, scale),
          width: widget.width.isFinite ? widget.width : null,
          height: widget.height,
          decoration: ShapeDecoration(
            color: ArenaColors.inkSoft,
            shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(bevel),
              side: BorderSide(
                color: lit
                    ? widget.accent
                    : widget.accent.withValues(alpha: 0.55),
                width: widget.hero || _hovered ? 2.2 : 1.5,
              ),
            ),
            shadows: [
              BoxShadow(
                color: widget.accent.withValues(
                  alpha: _hovered ? 0.52 : (widget.hero ? 0.32 : 0.16),
                ),
                blurRadius: _hovered ? 34 : (widget.hero ? 24 : 14),
                spreadRadius: _hovered ? 2 : 0,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.80),
                blurRadius: 24,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: ClipPath(
            clipper: ShapeBorderClipper(
              shape: BeveledRectangleBorder(
                borderRadius: BorderRadius.circular(bevel),
              ),
            ),
            child: ArenaShimmer(
              enabled: widget.hero || _hovered,
              borderRadius: 4,
              intensity: widget.hero ? 0.24 : 0.20,
              period: const Duration(milliseconds: 2800),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Key art with smooth zoom on hover
                  AnimatedScale(
                    scale: _hovered ? 1.09 : 1.01,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    child: Image.asset(
                      widget.imageAsset,
                      fit: BoxFit.cover,
                      alignment: widget.landscape
                          ? const Alignment(0, -0.25)
                          : Alignment.center,
                      errorBuilder: (_, __, ___) => ColoredBox(
                        color: ArenaColors.panelElevated,
                      ),
                    ),
                  ),
                  // Dramatic bottom scrim for crisp white/amber condensed titles
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          widget.accent.withValues(alpha: 0.10),
                          Colors.transparent,
                          ArenaColors.ink.withValues(alpha: 0.72),
                          ArenaColors.ink.withValues(alpha: 0.96),
                        ],
                        stops: const [0.0, 0.34, 0.68, 1.0],
                      ),
                    ),
                  ),
                  // Top angled live tag badge
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Transform(
                      transform: Matrix4.skewX(-0.22),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: ArenaColors.ink.withValues(alpha: 0.88),
                          border: Border.all(
                            color: widget.accent,
                            width: 1.2,
                          ),
                        ),
                        child: Transform(
                          transform: Matrix4.skewX(0.22),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.hero) ...[
                                Container(
                                  width: 6,
                                  height: 6,
                                  color: widget.accent,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                widget.tag,
                                style: ArenaText.ui(
                                  size: widget.hero ? 10 : 9.5,
                                  weight: FontWeight.w700,
                                  letterSpacing: 0.9,
                                  color: widget.accent,
                                  height: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Bottom headline + subtitle + slanted trigger
                  Positioned(
                    left: widget.hero ? 18 : 14,
                    right: widget.hero ? 18 : 14,
                    bottom: widget.hero ? 18 : 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ArenaText.display(
                              size: widget.hero
                                  ? (widget.landscape ? 32 : 34)
                                  : (widget.height < 180 ? 20 : 25),
                              weight: FontWeight.w900,
                              color: ArenaColors.cream,
                              letterSpacing: 1.0,
                              height: 0.92,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ArenaText.ui(
                            size: widget.hero ? 12.5 : 11,
                            weight: FontWeight.w500,
                            color: ArenaColors.cream.withValues(alpha: 0.84),
                            height: 1.15,
                          ),
                        ),
                        SizedBox(height: widget.hero ? 14 : 10),
                        Transform(
                          transform: Matrix4.skewX(-0.18),
                          child: Container(
                            width: double.infinity,
                            height: widget.hero ? 46 : (widget.height < 180 ? 34 : 40),
                            decoration: BoxDecoration(
                              gradient: widget.hero
                                  ? ArenaColors.goldGradient
                                  : LinearGradient(
                                      colors: [
                                        widget.accent,
                                        widget.accent.withValues(alpha: 0.78),
                                      ],
                                    ),
                              boxShadow: [
                                BoxShadow(
                                  color: widget.accent.withValues(alpha: 0.45),
                                  blurRadius: 14,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Transform(
                              transform: Matrix4.skewX(0.18),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    widget.hero
                                        ? Icons.play_arrow_rounded
                                        : (widget.active
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.arrow_forward_rounded),
                                    size: widget.hero ? 22 : 17,
                                    color: ArenaColors.ink,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    widget.ctaLabel,
                                    style: ArenaText.display(
                                      size: widget.hero
                                          ? 20
                                          : (widget.height < 180 ? 15 : 17),
                                      weight: FontWeight.w900,
                                      letterSpacing: 1.2,
                                      color: ArenaColors.ink,
                                      fontStyle: FontStyle.italic,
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SkewOutlineAction extends StatefulWidget {
  const _SkewOutlineAction({
    required this.label,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  State<_SkewOutlineAction> createState() => _SkewOutlineActionState();
}

class _SkewOutlineActionState extends State<_SkewOutlineAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _hovered ? -2.5 : 0, 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: ShapeDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                widget.accent.withValues(alpha: _hovered ? 0.24 : 0.12),
                ArenaColors.panel.withValues(alpha: 0.94),
                ArenaColors.inkSoft.withValues(alpha: 0.96),
              ],
            ),
            shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: _hovered
                    ? widget.accent
                    : widget.accent.withValues(alpha: 0.48),
                width: _hovered ? 1.6 : 1.2,
              ),
            ),
            shadows: [
              BoxShadow(
                color: widget.accent.withValues(alpha: _hovered ? 0.30 : 0.08),
                blurRadius: _hovered ? 20 : 12,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: ShapeDecoration(
                  color: widget.accent.withValues(alpha: _hovered ? 0.32 : 0.18),
                  shape: BeveledRectangleBorder(
                    borderRadius: BorderRadius.circular(7),
                    side: BorderSide(color: widget.accent, width: 1.2),
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(widget.icon, color: widget.accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ArenaText.display(
                          size: 19,
                          weight: FontWeight.w900,
                          letterSpacing: 1.0,
                          color: ArenaColors.cream,
                          fontStyle: FontStyle.italic,
                          height: 0.96,
                        ),
                      ),
                    ),
                    if (widget.subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ArenaText.ui(
                          size: 11,
                          weight: FontWeight.w500,
                          color: ArenaColors.creamMuted,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 28,
                height: 28,
                decoration: ShapeDecoration(
                  color: _hovered
                      ? widget.accent
                      : widget.accent.withValues(alpha: 0.14),
                  shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(5)),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: _hovered ? ArenaColors.ink : widget.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
