import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app.dart' show appNavigatorKey;
import '../models/match_state.dart';
import '../models/rank_info.dart';
import '../services/audio_service.dart';
import '../services/auth_service.dart';
import '../services/friend_lookup.dart';
import '../services/socket_service.dart';

enum LobbyStatus { idle, queuing, inRoom, inMatch }

class AppState extends ChangeNotifier {
  late final String backendUrl;
  late final AuthService auth;
  final SocketService socket = SocketService();

  AppState() {
    String? url;

    // 1. Query parameter has highest priority (web only, safe on all platforms)
    try {
      final queryBackend = Uri.base.queryParameters['backend'];
      if (queryBackend != null && queryBackend.isNotEmpty) {
        url = queryBackend;
      }
    } catch (_) {}

    // 2. Compile-time dart-define
    if (url == null) {
      const envUrl = String.fromEnvironment('BACKEND_URL');
      if (envUrl.isNotEmpty) {
        url = envUrl;
      }
    }

    // 3. Auto-detect localhost web development
    if (url == null && kIsWeb) {
      try {
        final host = Uri.base.host.toLowerCase();
        if (host == 'localhost' || host == '127.0.0.1') {
          url = 'http://localhost:3000';
        }
      } catch (_) {}
    }

    // 4. Fallback to default production URL
    url ??= 'https://capture-tens-arena.onrender.com';

    backendUrl = url;
    auth = AuthService(baseUrl: backendUrl);
    
    // Check for cached session on init and restore it
    _checkCachedSession();
  }

  String? token;
  String? userId;
  String? username;
  MatchState? match;
  LobbyStatus lobbyStatus = LobbyStatus.idle;
  String? roomCode;
  List<String> roomPlayerNames = [];
  int roomPlayerCount = 1;
  int roomCapacity = 4;
  String? errorMessage;
  final Set<String> _leftMatchIds = {}; // Track left matches to ignore stale server updates
  
  // Rank info & Statistics
  RankInfo? rankInfo;
  Map<String, dynamic>? lastRankUpdate; // from rank:updated socket event
  Map<String, dynamic>? statistics;

  // Friends & Party
  List<Map<String, dynamic>> friends = [];
  List<Map<String, dynamic>> friendSearchResults = [];
  bool friendsLoading = false;
  bool friendSearchLoading = false;
  String friendSearchQuery = "";
  String? friendsError;
  String? friendSearchError;
  String? friendActionError;
  int _friendSearchGeneration = 0;
  Map<String, bool> friendOnlineStatus = {}; // userId -> online
  List<dynamic>? party; // null if not in party
  Map<String, dynamic>? pendingPartyInvite;
  Map<String, dynamic>? pendingRoomInvite;
  List<Map<String, dynamic>> roomPlayers = [];

  /// Plain-words good news (new friend request, party invite sent /
  /// declined). Shown as a green toast by the lobby — errors still go
  /// through errorMessage (red). PR-B (F5/F7).
  String? infoMessage;

  /// In-match announcements (player left, inactive bot replacement, trump declared)
  String? matchAnnouncement;

  /// Whether friends have been loaded at least once, so the "new
  /// friend request" toast only fires for requests that arrived after
  /// the first load — never for ones already waiting at login.
  bool _friendsLoadedOnce = false;
  
  // Username choice (PR-C): true once the player has picked their own
  // username. Null while unknown (not yet fetched from /users/me). The
  // prompt appears at first game entry, never at login, and only once.
  bool? hasChosenUsername;
  // True while the "Choose your username" dialog must be on screen.
  bool usernameChoiceRequested = false;
  // Game entry held back while the username dialog is open; runs right
  // after a successful claim.
  VoidCallback? _pendingGameEntry;

  // Cached session info (for "Continue as" flow)
  String? cachedUsername;
  String? cachedUserId;
  bool isAuthChecking = true;
  bool get hasCachedSession => cachedUsername != null;

  // Emotes
  Map<String, dynamic>? latestEmote; // {seat, username, emote}
  
  // Achievement toasts
  List<Map<String, dynamic>> pendingAchievements = [];

  bool get isLoggedIn => token != null;

  /// True for guest (anonymous) accounts.
  ///
  /// PR-B (F10): this is the server's `guest` flag — from the session
  /// at login, refreshed from /users/me (the DB) on every rank fetch.
  /// The old username-prefix check is only a fallback for a cached
  /// session restored before /users/me has answered.
  bool? _isGuestFlag;
  bool get isGuest {
    if (_isGuestFlag == true) return true;
    if (_isGuestFlag == false && hasChosenUsername == true) return false;
    return username != null && username!.toLowerCase().startsWith('guest');
  }

  /// Incoming friend requests waiting for a reply — drives the lobby
  /// Friends badge (F5).
  int get incomingRequestCount => friends
      .where((f) => f["status"] == "pending" && f["isRequester"] != true)
      .length;

  // ── Cached session check ───────────────────────────────────────────────────

  /// Stores a fresh session, including the server's real guest flag
  /// (PR-B F10) — never inferred from the username here.
  void _applySession(GuestSession session) {
    token = session.token;
    userId = session.userId;
    username = session.username;
    _isGuestFlag = session.isGuest;
    hasChosenUsername = session.hasChosenUsername;
  }

  Future<void> _checkCachedSession() async {
    try {
      final session = await auth.getCachedSession();
      if (session != null) {
        try {
          await auth.fetchMe(session.token);
          cachedUsername = session.username;
          cachedUserId = session.userId;
          
          // Auto-restore session since it is valid
          _applySession(session);
          _connectSocket();
          _fetchInitialData();
        } catch (_) {
          await auth.clearSession();
          cachedUsername = null;
          cachedUserId = null;
        }
      }
    } finally {
      isAuthChecking = false;
      notifyListeners();
    }
  }

  // ── Auth & connection ────────────────────────────────────────────────────

  Future<void> continueAsExisting() async {
    final session = await auth.getCachedSession();
    if (session == null) throw Exception('No cached session');
    
    // Validate the token with the backend first
    Map<String, dynamic> me;
    try {
      me = await auth.fetchMe(session.token);
    } catch (e) {
      await auth.clearSession();
      cachedUsername = null;
      cachedUserId = null;
      notifyListeners();
      rethrow;
    }
    final user = me['user'] as Map<String, dynamic>?;

    _applySession(session);
    if (user != null) {
      if (user['username'] is String) username = user['username'] as String;
      if (user['hasChosenUsername'] is bool) hasChosenUsername = user['hasChosenUsername'] as bool;
      if (user['guest'] is bool) _isGuestFlag = user['guest'] as bool;
    }
    _connectSocket();
    // Fetch rank and friends in background
    _fetchInitialData();
    notifyListeners();
  }

  Future<void> tryRestoreSession() async {
    final session = await auth.getCachedSession();
    if (session == null) return;
    _applySession(session);
    _connectSocket();
    _fetchInitialData();
    notifyListeners();
  }

  Future<void> bootGuest() async {
    final session = await auth.guestLogin();
    _applySession(session);
    _connectSocket();
    _fetchInitialData();
    notifyListeners();
  }

  Future<void> loginWithGoogle() async {
    final session = await auth.googleLogin();
    _applySession(session);
    _connectSocket();
    _fetchInitialData();
    notifyListeners();
  }

  Future<void> loginWithGoogleIdToken(
    String idToken, {
    String? username,
  }) async {
    final session = await auth.googleLoginWithIdToken(
      idToken,
      username: username,
    );
    _applySession(session);
    if (username != null && username.isNotEmpty) {
      this.username = session.username;
    }
    _connectSocket();
    _fetchInitialData();
    notifyListeners();
  }

  Future<void> _fetchInitialData() async {
    try { await fetchRankInfo(); } catch (_) {}
    try { await fetchFriends(); } catch (_) {}
    // PR-B (F6): pull the initial online snapshot for the lobby dots.
    requestFriendStatuses();
  }

  Future<void> logout() async {
    // PR-A (G3): forget the cached Google account too, so the next visit
    // to the login screen offers the account chooser instead of silently
    // re-picking the same Google account. A failure here must never block
    // the local logout. This is the ONLY place signOut runs automatically —
    // the login screen never signs out on mount.
    try {
      await auth.googleSignIn.signOut();
    } catch (error) {
      debugPrint('[AppState] Google signOut on logout failed: $error');
    }
    await auth.clearSession();
    token = null;
    userId = null;
    username = null;
    hasChosenUsername = null;
    usernameChoiceRequested = false;
    _pendingGameEntry = null;
    _isGuestFlag = null;
    infoMessage = null;
    matchAnnouncement = null;
    _friendsLoadedOnce = false;
    match = null;
    rankInfo = null;
    lastRankUpdate = null;
    friends = [];
    friendSearchResults = [];
    friendSearchQuery = "";
    friendsLoading = false;
    friendSearchLoading = false;
    friendsError = null;
    friendSearchError = null;
    friendActionError = null;
    _friendSearchGeneration++;
    friendOnlineStatus = {};
    party = null;
    pendingPartyInvite = null;
    pendingRoomInvite = null;
    roomPlayers = [];
    cachedUsername = null;
    cachedUserId = null;
    socket.disconnect();
    notifyListeners();
  }

  void _connectSocket() {
    AudioService.instance.init();
    socket.connect(
      token: token!,
      baseUrl: backendUrl,
      onMatchState: _onMatchState,
      onMatchCreated: _onMatchCreated,
      onQueueJoined: _onQueueJoined,
      onQueueCancelled: _onQueueCancelled,
      onRoomCreated: _onRoomCreated,
      onRoomJoined: _onRoomJoined,
      onRoomUpdated: _onRoomUpdated,
      onRoomInvited: _onRoomInvited,
      onRoomLeft: _onRoomLeft,
      onPartyUpdated: _onPartyUpdated,
      onPartyInvited: _onPartyInvited,
      onRankUpdated: _onRankUpdated,
      onFriendStatus: _onFriendStatus,
      onFriendsChanged: _onFriendsChanged,
      onFriendsStatusList: _onFriendsStatusList,
      onPartyInviteSent: _onPartyInviteSent,
      onPartyDeclined: _onPartyDeclined,
      onEmoteReceived: _onEmoteReceived,
      onAchievementUnlocked: _onAchievementUnlocked,
      onPlayerBotReplaced: _onPlayerBotReplaced,
      onMatchAnnouncement: _onMatchAnnouncement,
      onError: _onError,
      onConnected: _onSocketConnected,
    );
  }

  // ── Socket event handlers ─────────────────────────────────────────────────

  void _onMatchState(Map<String, dynamic> json) {
    // debug: print('[AppState] match:state received, phase=${json['phase']}, id=${json['id']}');
    final incoming = MatchState.fromJson(json);
    // Never resurrect a match we already left — regardless of the phase
    // the re-broadcast claims. The old code cleared this guard on ANY
    // non-'complete' state for the same id, and the server re-broadcasts
    // a stored match on reconnect (reconnectMatch) — so after Home /
    // Leave, and again after "Play as Guest" re-login, the finished
    // match came back, the lobby auto-navigated to /game, and the
    // victory modal reappeared on top of a dead game. A left match id
    // is dead forever; a genuinely new match always gets a new id, and
    // only then is the guard cleared.
    // A left match id is dead forever; a genuinely new match always gets
    // a new id. Any incoming broadcasts from a left match are ignored.
    if (_leftMatchIds.contains(incoming.id)) {
      debugPrint('[AppState] ignoring match:state for left match ${incoming.id}');
      return;
    }
    // Stale-broadcast guard: the in-memory matchStore is per-process
    // while the socket adapter is shared, so an older match:state can
    // arrive after a newer one. A stale state must never rewind the
    // game — it is what returned a played card to the hand and put the
    // timer under the wrong player in Round 10 (trick 6). A new match
    // always has a new id, so this only ever compares states of the
    // same match.
    if (match != null && incoming.id == match!.id) {
      final current = match!;
      if (incoming.turnGeneration < current.turnGeneration ||
          (incoming.turnGeneration == current.turnGeneration &&
              incoming.updatedAt < current.updatedAt)) {
        debugPrint(
            '[AppState] ignoring stale match:state '
            '(gen ${incoming.turnGeneration}/${incoming.updatedAt} '
            '< held ${current.turnGeneration}/${current.updatedAt})');
        return;
      }
    }
    // Duplicate-card detector (log only): hand + current trick must
    // never contain the same card id twice. The engine simulation
    // (300 games) and the server invariant say this cannot happen at
    // state level, so if it ever appears on screen it is a rendering
    // or stale-state problem — log it with the full ids instead of
    // failing silently.
    final seenIds = <String, String>{};
    for (final card in incoming.hand) {
      final prev = seenIds[card.id];
      if (prev != null) {
        debugPrint('[AppState] DUPLICATE card ${card.id} in hand (also in $prev)');
      }
      seenIds[card.id] = 'hand';
    }
    final trick = incoming.currentTrick;
    if (trick != null) {
      for (final play in trick.plays) {
        final prev = seenIds[play.card.id];
        if (prev != null) {
          debugPrint(
              '[AppState] DUPLICATE card ${play.card.id} in trick (also in $prev)');
        }
        seenIds[play.card.id] = 'trick';
      }
    }
    match = incoming;
    // Set inMatch for any active phase so reconnecting players are navigated correctly
    const activePhases = {'deal-five', 'power-select', 'deal-rest', 'playing', 'trick-resolving', 'complete'};
    if (activePhases.contains(match!.phase)) {
      lobbyStatus = LobbyStatus.inMatch;
    }
    notifyListeners();
  }

  void _onMatchCreated(Map<String, dynamic> json) {
    // debug: print('[AppState] match:created received: $json');
    lobbyStatus = LobbyStatus.inMatch;
    notifyListeners();
  }

  void _onQueueJoined(Map<String, dynamic> _) {
    lobbyStatus = LobbyStatus.queuing;
    notifyListeners();
  }

  void _onQueueCancelled(Map<String, dynamic> _) {
    // The server also notifies party members when one member cancels the
    // shared search. Avoid touching a real match if a late event arrives.
    if (lobbyStatus != LobbyStatus.queuing) return;
    match = null;
    lobbyStatus = LobbyStatus.idle;
    notifyListeners();
  }

  void _onRoomCreated(Map<String, dynamic> json) {
    roomCode = json['code'] as String?;
    roomPlayers = [
      if (userId != null && username != null)
        {'userId': userId!, 'username': username!}
    ];
    roomPlayerNames = username == null ? [] : [username!];
    roomPlayerCount = roomPlayers.length;
    roomCapacity = 4;
    lobbyStatus = LobbyStatus.inRoom;
    notifyListeners();
  }

  void _onRoomJoined(Map<String, dynamic> json) {
    // Joining clients must retain the code too, so they can start the room
    // with bots and see the same room banner as its creator.
    roomCode = json['code'] as String? ?? roomCode;
    lobbyStatus = LobbyStatus.inRoom;
    notifyListeners();
  }

  void _onRoomUpdated(Map<String, dynamic> json) {
    final code = json['code'];
    if (code is String && code.isNotEmpty) roomCode = code;

    final rawPlayers = json['players'];
    if (rawPlayers is List) {
      roomPlayers = rawPlayers
          .whereType<Map>()
          .map((p) => Map<String, dynamic>.from(p))
          .toList(growable: false);
      roomPlayerNames = roomPlayers
          .map((player) => player['username'])
          .whereType<String>()
          .toList(growable: false);
    }
    roomPlayerCount = (json['playerCount'] as num?)?.toInt() ?? roomPlayerNames.length;
    roomCapacity = (json['capacity'] as num?)?.toInt() ?? 4;
    lobbyStatus = LobbyStatus.inRoom;
    notifyListeners();
  }

  void _onRoomInvited(Map<String, dynamic> json) {
    pendingRoomInvite = json;
    notifyListeners();
  }

  void _onRoomLeft() {
    roomCode = null;
    roomPlayers = [];
    roomPlayerNames = [];
    roomPlayerCount = 1;
    roomCapacity = 4;
    lobbyStatus = LobbyStatus.idle;
    notifyListeners();
  }

  void _onPartyUpdated(Map<String, dynamic> json) {
    party = json['party'] as List<dynamic>?;
    notifyListeners();
  }

  void _onPartyInvited(Map<String, dynamic> json) {
    pendingPartyInvite = json;
    notifyListeners();
  }

  void _onRankUpdated(Map<String, dynamic> json) {
    lastRankUpdate = json;
    // Update local rank info with new MMR
    final newMmr = json['newMmr'] as int?;
    if (newMmr != null) {
      rankInfo = RankInfo.fromMmr(newMmr, peakMmr: rankInfo?.peakMmr ?? newMmr, wins: rankInfo?.wins ?? 0, losses: rankInfo?.losses ?? 0);
    }
    notifyListeners();
  }

  void _onFriendStatus(Map<String, dynamic> json) {
    final fUserId = json['userId'] as String?;
    final status = json['status'] as String?;
    if (fUserId != null && status != null) {
      friendOnlineStatus[fUserId] = status == 'online';
      notifyListeners();
    }
  }

  void _onFriendsChanged(Map<String, dynamic> json) {
    // Requests and accept/remove actions are initiated over HTTP, but notify
    // connected clients over Socket.IO so their list stays current in real time.
    final msg = json['message'] as String?;
    if (msg != null && msg.isNotEmpty) {
      infoMessage = msg;
    }
    fetchFriends();
    requestFriendStatuses();
    if (friendSearchQuery.length >= 2) {
      searchFriends(friendSearchQuery);
    }
  }

  /// PR-B (F6): the initial online snapshot for every friend — the
  /// answer to 'friends:status' that the client used to drop on the
  /// floor. Individual 'friend:status' events keep it fresh afterwards.
  void _onFriendsStatusList(Map<String, dynamic> json) {
    final statuses = json['statuses'];
    if (statuses is! List) return;
    var changed = false;
    for (final entry in statuses) {
      if (entry is! Map) continue;
      final id = entry['userId']?.toString();
      if (id == null || id.isEmpty) continue;
      final online = entry['online'] == true;
      if (friendOnlineStatus[id] != online) {
        friendOnlineStatus[id] = online;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  /// PR-B (F7): the server confirms the invite reached a live
  /// account, so the inviter is not left guessing.
  void _onPartyInviteSent(Map<String, dynamic> json) {
    final name = json['targetUsername']?.toString() ?? 'your friend';
    infoMessage = 'Party invite sent to $name';
    notifyListeners();
  }

  /// PR-B (F7): the receiver declined — previously the inviter never
  /// found out and the invite hung around forever.
  void _onPartyDeclined(Map<String, dynamic> json) {
    final name = json['by']?.toString() ?? 'Your friend';
    infoMessage = '$name declined your party invite.';
    notifyListeners();
  }

  /// A (re)connect is a fresh chance to pull friend state missed while
  /// offline (F5). Harmless on first connect — _fetchInitialData
  /// fetches the same data, and both are idempotent GETs.
  void _onSocketConnected() {
    fetchFriends();
    requestFriendStatuses();
  }

  void _onError(String msg) {
    errorMessage = msg;
    if (msg.contains('Invalid auth token') || msg.contains('Missing auth token')) {
      logout();
    } else if (msg.contains('User is not seated in this match') && match != null) {
      _leftMatchIds.add(match!.id);
      match = null;
      lobbyStatus = LobbyStatus.idle;
      notifyListeners();
    } else {
      notifyListeners();
    }
  }

  void _onEmoteReceived(Map<String, dynamic> json) {
    latestEmote = json;
    AudioService.instance.playEmote();
    AudioService.instance.hapticLight();
    notifyListeners();
    // Auto-clear after 2.5 seconds
    Future.delayed(const Duration(milliseconds: 2500), () {
      if (latestEmote == json) {
        latestEmote = null;
        notifyListeners();
      }
    });
  }

  void _onAchievementUnlocked(Map<String, dynamic> json) {
    final achievements = json['achievements'] as List<dynamic>? ?? [];
    for (final a in achievements) {
      if (a is Map<String, dynamic>) {
        pendingAchievements.add(a);
      }
    }
    AudioService.instance.playAchievement();
    AudioService.instance.hapticHeavy();
    notifyListeners();
  }

  void _onPlayerBotReplaced(Map<String, dynamic> json) {
    final replacedId = json['userId']?.toString();
    final uName = json['username']?.toString() ?? 'A player';
    final reason = json['reason']?.toString() ?? 'left';
    if (replacedId != null && replacedId == userId && match != null) {
      _leftMatchIds.add(match!.id);
      match = null;
      lobbyStatus = LobbyStatus.idle;
      errorMessage = reason == 'disconnected'
          ? 'You were disconnected for too long. A bot took your seat.'
          : 'You left the match.';
      notifyListeners();
      return;
    }
    if (reason == 'inactive') {
      matchAnnouncement = '$uName was inactive and left the game. Bot took over!';
    } else {
      matchAnnouncement = '$uName left the game. Bot took over!';
    }
    notifyListeners();
  }

  void _onMatchAnnouncement(Map<String, dynamic> json) {
    final msg = json['message']?.toString();
    if (msg != null && msg.isNotEmpty) {
      matchAnnouncement = msg;
      notifyListeners();
    }
  }

  void clearMatchAnnouncement() {
    matchAnnouncement = null;
    notifyListeners();
  }

  void dismissAchievement() {
    if (pendingAchievements.isNotEmpty) {
      pendingAchievements.removeAt(0);
      notifyListeners();
    }
  }

  void sendEmote(String emote) {
    if (match != null) {
      socket.sendEmote(match!.id, emote);
    }
  }

  void clearError() {
    errorMessage = null;
    notifyListeners();
  }

  void clearInfo() {
    infoMessage = null;
    notifyListeners();
  }

  void clearRankUpdate() {
    lastRankUpdate = null;
    notifyListeners();
  }

  // ── Rank ─────────────────────────────────────────────────────────────────

  Future<void> fetchRankInfo() async {
    if (token == null) return;
    try {
      final data = await auth.fetchMe(token!);
      final meUser = data['user'] as Map<String, dynamic>?;
      if (meUser != null) {
        if (meUser['hasChosenUsername'] is bool) {
          hasChosenUsername = meUser['hasChosenUsername'] as bool;
        }
        if (meUser.containsKey('guest')) {
          _isGuestFlag = meUser['guest'] == true;
        }
      }
      final ranking = data['ranking'] as Map<String, dynamic>?;
      if (ranking != null) {
        rankInfo = RankInfo.fromJson(ranking);
      } else {
        rankInfo = RankInfo.fromMmr(0);
      }
      statistics = data['statistics'] as Map<String, dynamic>?;
      notifyListeners();
    } catch (_) {
      rankInfo = RankInfo.fromMmr(0);
      statistics = null;
    }
  }

  // ── Friends & Party ──────────────────────────────────────────────────────

  Future<void> fetchFriends() async {
    final sessionToken = token;
    if (sessionToken == null) return;
    friendsLoading = true;
    friendsError = null;
    notifyListeners();
    try {
      final loadedFriends = await auth.fetchFriends(sessionToken);
      if (token != sessionToken) return;
      // PR-B (F5): only requests that arrived since the last refresh
      // get a toast — the first load after login seeds the seen set
      // silently, so old requests never spam the player.
      final fresh = newIncomingFriendRequests(friends, loadedFriends);
      if (_friendsLoadedOnce && fresh.isNotEmpty) {
        final firstName = (fresh.first['user'] is Map)
            ? (fresh.first['user'] as Map)['username']?.toString() ?? 'Someone'
            : 'Someone';
        infoMessage = fresh.length == 1
            ? 'New friend request from $firstName'
            : '${fresh.length} new friend requests';
      }
      _friendsLoadedOnce = true;
      friends = loadedFriends;
      requestFriendStatuses();
    } catch (e) {
      if (token != sessionToken) return;
      friendsError = e.toString().replaceFirst("Exception: ", "");
    } finally {
      if (token == sessionToken) {
        friendsLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> searchFriends(String query) async {
    final q = query.trim();
    friendSearchQuery = q;
    final generation = ++_friendSearchGeneration;
    if (token == null) {
      friendSearchResults = [];
      friendSearchLoading = false;
      friendSearchError = "Sign in to search for players";
      notifyListeners();
      return;
    }
    friendSearchError = null;
    if (q.length < 2) {
      friendSearchResults = [];
      friendSearchLoading = false;
      notifyListeners();
      return;
    }
    friendSearchLoading = true;
    notifyListeners();
    try {
      final results = await auth.searchUsers(token!, q);
      // Drop stale responses when someone keeps typing.
      if (generation != _friendSearchGeneration) return;
      friendSearchResults = results;
    } catch (e) {
      if (generation != _friendSearchGeneration) return;
      friendSearchResults = [];
      friendSearchError = e.toString().replaceFirst("Exception: ", "");
    } finally {
      if (generation == _friendSearchGeneration) {
        friendSearchLoading = false;
        notifyListeners();
      }
    }
  }

  /// Exact-username lookup for the send-request confirm step (F2/F3).
  /// Returns the matches, or null when the lookup itself failed (the
  /// plain-words reason is in [friendActionError]).
  Future<List<Map<String, dynamic>>?> lookupExactFriend(String username) async {
    final sessionToken = token;
    if (sessionToken == null) {
      friendActionError = "Sign in to manage friends";
      notifyListeners();
      return null;
    }
    friendActionError = null;
    try {
      return await auth.lookupUsers(sessionToken, username.trim());
    } catch (e) {
      friendActionError = e.toString().replaceFirst("Exception: ", "");
      notifyListeners();
      return null;
    }
  }

  Future<bool> sendFriendRequest(String targetUsername, {String? userId}) async {
    final sessionToken = token;
    if (sessionToken == null) {
      friendActionError = "Sign in to manage friends";
      notifyListeners();
      return false;
    }
    friendActionError = null;
    try {
      // PR-B (F2/F3): userId targets the exact account the player
      // confirmed; the bare-username path is a fallback only.
      await auth.sendFriendRequest(sessionToken, targetUsername.trim(), userId: userId);
      if (token != sessionToken) return false;
      await fetchFriends();
      await _refreshFriendSearchIfNeeded();
      return true;
    } catch (e) {
      friendActionError = e.toString().replaceFirst("Exception: ", "");
      notifyListeners();
      return false;
    }
  }

  Future<bool> acceptFriendRequest(String friendId) async {
    final sessionToken = token;
    if (sessionToken == null) {
      friendActionError = "Sign in to manage friends";
      notifyListeners();
      return false;
    }
    friendActionError = null;
    try {
      await auth.acceptFriendRequest(sessionToken, friendId);
      if (token != sessionToken) return false;
      await fetchFriends();
      await _refreshFriendSearchIfNeeded();
      return true;
    } catch (e) {
      friendActionError = e.toString().replaceFirst("Exception: ", "");
      notifyListeners();
      return false;
    }
  }

  Future<bool> removeFriend(String friendId) async {
    final sessionToken = token;
    if (sessionToken == null) {
      friendActionError = "Sign in to manage friends";
      notifyListeners();
      return false;
    }
    friendActionError = null;
    try {
      await auth.removeFriend(sessionToken, friendId);
      if (token != sessionToken) return false;
      await fetchFriends();
      await _refreshFriendSearchIfNeeded();
      return true;
    } catch (e) {
      friendActionError = e.toString().replaceFirst("Exception: ", "");
      notifyListeners();
      return false;
    }
  }

  Future<void> _refreshFriendSearchIfNeeded() async {
    if (friendSearchQuery.length >= 2) {
      await searchFriends(friendSearchQuery);
    } else {
      friendSearchResults = [];
      friendSearchError = null;
    }
  }
  void inviteToParty(String targetUserId) {
    socket.inviteToParty(targetUserId);
  }

  void acceptPartyInvite([String? partyIdOverride]) {
    final partyId = partyIdOverride ?? pendingPartyInvite?['partyId'];
    if (partyId == null) return;
    socket.acceptPartyInvite(partyId);
    pendingPartyInvite = null;
    notifyListeners();
  }

  void declinePartyInvite([String? partyIdOverride]) {
    final partyId = partyIdOverride ?? pendingPartyInvite?['partyId']?.toString();
    pendingPartyInvite = null;
    if (partyId != null && partyId.isNotEmpty) {
      socket.declinePartyInvite(partyId);
    }
    notifyListeners();
  }

  void leaveParty() {
    socket.leaveParty();
    party = null;
    notifyListeners();
  }

  void requestFriendStatuses() {
    socket.requestFriendStatuses();
  }

  /// Checks if another player is an accepted friend.
  bool isFriend(String? targetUserId) {
    if (targetUserId == null || targetUserId.isEmpty || targetUserId == userId) return false;
    return friends.any((f) {
      final u = f['user'];
      final uId = u is Map ? u['id']?.toString() : null;
      return (uId == targetUserId || f['id']?.toString() == targetUserId) && f['status'] == 'accepted';
    });
  }

  /// Checks if a friend request is pending for another player.
  bool isFriendPending(String? targetUserId) {
    if (targetUserId == null || targetUserId.isEmpty || targetUserId == userId) return false;
    return friends.any((f) {
      final u = f['user'];
      final uId = u is Map ? u['id']?.toString() : null;
      return (uId == targetUserId || f['id']?.toString() == targetUserId) && f['status'] == 'pending';
    });
  }

  /// Invites a friend to join the current private room.
  void inviteToRoom(String targetUserId) {
    if (roomCode != null && roomCode!.isNotEmpty) {
      socket.inviteToRoom(targetUserId, roomCode!);
    }
  }

  /// Accepts an incoming private room invitation.
  void acceptRoomInvite([String? codeOverride]) {
    final code = codeOverride ?? pendingRoomInvite?['code']?.toString();
    pendingRoomInvite = null;
    if (code != null && code.isNotEmpty) {
      joinRoom(code);
    }
    notifyListeners();
  }

  /// Declines an incoming private room invitation.
  void declineRoomInvite() {
    pendingRoomInvite = null;
    notifyListeners();
  }

  /// Leaves the active private room and returns to idle lobby.
  void leaveRoom() {
    socket.leaveRoom();
    roomCode = null;
    roomPlayers = [];
    roomPlayerNames = [];
    roomPlayerCount = 1;
    roomCapacity = 4;
    lobbyStatus = LobbyStatus.idle;
    notifyListeners();
  }

  // ── Username choice (PR-C) ───────────────────────────────────────────

  /// Asks /users/me for the flag when it is still unknown. Returns true
  /// when the flag is known afterwards.
  Future<bool> refreshUsernameFlag() async {
    if (token == null) return false;
    try {
      final data = await auth.fetchMe(token!);
      final user = data['user'] as Map<String, dynamic>?;
      if (user != null && user['hasChosenUsername'] is bool) {
        hasChosenUsername = user['hasChosenUsername'] as bool;
        notifyListeners();
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// Live availability check for the dialog. Returns the server's answer
  /// ({available, reason, message, suggestions}) or null on transport
  /// failure — the dialog then shows a generic retry message.
  Future<Map<String, dynamic>?> checkUsernameAvailability(String username) async {
    if (token == null) return null;
    try {
      return await auth.checkUsernameAvailability(token!, username);
    } catch (_) {
      return null;
    }
  }

  /// Claims the chosen username. On success the fresh JWT replaces the old
  /// session, the socket reconnects with it, and the player moves on:
  ///  • If this was the post-login chooser (no route to pop), go to /lobby.
  ///  • If this was a mid-game prompt (_pendingGameEntry set), pop back
  ///    and start the game after the socket reconnects.
  /// Throws a plain-words Exception on failure.
  Future<void> claimUsername(String username) async {
    if (token == null) throw Exception('Sign in first, then choose a username.');
    final session = await auth.claimUsername(token!, username);
    token = session.token;
    userId = session.userId;
    this.username = session.username;
    cachedUsername = session.username;
    hasChosenUsername = true;
    usernameChoiceRequested = false;
    // The name lives in the JWT, so the socket must reconnect with the new
    // token — otherwise the game would still see the old temporary name.
    socket.disconnect();
    await Future.delayed(const Duration(milliseconds: 300));
    _connectSocket();
    notifyListeners();

    final nav = appNavigatorKey.currentState;
    final pending = _pendingGameEntry;
    _pendingGameEntry = null;

    if (pending != null && nav != null && nav.canPop()) {
      // Mid-game prompt: pop back to lobby, wait for socket, start game.
      nav.pop();
      for (int i = 0; i < 20; i++) {
        if (socket.connected) break;
        await Future.delayed(const Duration(milliseconds: 150));
      }
      pending.call();
    } else {
      // Post-login flow: replace with lobby (no route to pop to).
      nav?.pushReplacementNamed('/lobby');
    }
  }

  /// Changes an existing username. On success the fresh JWT replaces the
  /// old session and the socket reconnects. Used from Settings.
  Future<void> changeExistingUsername(String username) async {
    if (token == null) throw Exception('Sign in first.');
    final session = await auth.changeUsername(token!, username);
    token = session.token;
    userId = session.userId;
    this.username = session.username;
    cachedUsername = session.username;
    socket.disconnect();
    _connectSocket();
    notifyListeners();
  }

  /// Reconnects the socket if disconnected.
  void reconnectSocket() {
    if (token != null) {
      socket.disconnect();
      _connectSocket();
    }
  }
  /// Every way into a game funnels through here. Usernames are chosen at
  /// initial login / account creation, so players entering a game already
  /// have their username configured.
  Future<void> _startGame(VoidCallback start) async {
    if (!isLoggedIn) return;
    start();
  }

  // ── Game actions ─────────────────────────────────────────────────────────

  Future<void> queueRanked() async {
    await _startGame(() {
      print('[AppState] queueRanked called, socket connected=${socket.connected}');
      if (match != null) _leftMatchIds.add(match!.id);
      match = null;
      socket.queueRanked(mmr: rankInfo?.mmr ?? 0);
      lobbyStatus = LobbyStatus.queuing;
      notifyListeners();
    });
  }

  void startRankedQueueWithBots() {
    socket.startQueueWithBots();
  }

  /// Cancels ranked matchmaking without sending a match-leave event or
  /// requiring the screen to perform its own second navigation pop.
  void cancelRankedQueue() {
    socket.cancelRankedQueue();
    match = null;
    lobbyStatus = LobbyStatus.idle;
    errorMessage = null;
    notifyListeners();
  }

  Future<void> startOffline(String difficulty) async {
    await _startGame(() {
      print('[AppState] startOffline($difficulty) called, socket connected=${socket.connected}');
      if (match != null) {
        _leftMatchIds.add(match!.id);
        match = null;
      }
      if (!socket.connected && token != null) {
        _connectSocket();
      }
      socket.startOffline(difficulty);
      lobbyStatus = LobbyStatus.inMatch;
      notifyListeners();
    });
  }

  Future<void> createRoom() async {
    await _startGame(() {
      if (match != null) {
        _leftMatchIds.add(match!.id);
        match = null;
      }
      socket.createRoom();
    });
  }

  Future<void> joinRoom(String code) async {
    await _startGame(() {
      if (match != null) {
        _leftMatchIds.add(match!.id);
        match = null;
      }
      socket.joinRoom(code);
    });
  }

  void startRoomWithBots() {
    if (roomCode != null) {
      socket.startRoomWithBots(roomCode!);
    }
  }

  void selectPower(String suit) {
    final current = match;
    if (current == null) return;
    socket.selectPower(current.id, suit);
  }

  void playCard(String cardId) {
    final current = match;
    if (current == null) return;
    socket.playCard(current.id, cardId);
  }

  /// Called when player returns to home after a completed match.
  void leaveMatch() {
    // Remember so we ignore stale server updates. Never overwrite the
    // guard with null: a second leaveMatch() while match is already null
    // (double-tap, queue cancel) used to wipe it and let the stale
    // completed match come back.
    if (match != null) _leftMatchIds.add(match!.id);
    // Explicitly cancel any ranked search as well as marking a match leave.
    socket.cancelRankedQueue();
    socket.leaveMatch();
    match = null;
    lastRankUpdate = null;
    lobbyStatus = LobbyStatus.idle;
    roomCode = null;
    roomPlayers = [];
    roomPlayerNames = [];
    roomPlayerCount = 1;
    roomCapacity = 4;
    notifyListeners();
  }

  /// Which team the local player is on (A = seats 0,2 / B = seats 1,3).
  String get myTeam {
    if (match == null || userId == null) return 'A';
    final player = match!.players.firstWhere(
      (p) => p.userId == userId,
      orElse: () => match!.players.first,
    );
    return player.team;
  }

  /// Which seat the local player is sitting at (0, 1, 2, or 3).
  int get mySeat {
    if (match == null || userId == null) return 0; // Default to 0 for offline/spectator
    final player = match!.players.firstWhere(
      (p) => p.userId == userId,
      orElse: () => match!.players.first,
    );
    return player.seat;
  }
}
