import 'package:socket_io_client/socket_io_client.dart' as io;

typedef StateCallback = void Function(Map<String, dynamic> json);
typedef VoidJsonCallback = void Function(Map<String, dynamic> json);

class SocketService {
  io.Socket? _socket;
  String? _connectedToken;
  String? _connectedBaseUrl;
  final List<_PendingEmit> _pendingEmits = [];
  int _fallbackStage = 0;
  int _connectGeneration = 0;
  bool _retryingTransport = false;
  bool _isConnecting = false;

  static List<List<String>> _transportStrategies() => [
        ['websocket', 'polling'],
        ['polling', 'websocket'],
        ['polling'],
        ['websocket'],
      ];

  bool get connected => _socket?.connected ?? false;
  bool get isConnecting => _isConnecting;

  void connect({
    required String token,
    required String baseUrl,
    required StateCallback onMatchState,
    required VoidJsonCallback onMatchCreated,
    required VoidJsonCallback onQueueJoined,
    required VoidJsonCallback onQueueCancelled,
    required VoidJsonCallback onRoomCreated,
    required VoidJsonCallback onRoomJoined,
    required VoidJsonCallback onRoomUpdated,
    required VoidJsonCallback onRoomInvited,
    required void Function() onRoomLeft,
    required VoidJsonCallback onPartyUpdated,
    required VoidJsonCallback onPartyInvited,
    required VoidJsonCallback onRankUpdated,
    required VoidJsonCallback onFriendStatus,
    required VoidJsonCallback onFriendsChanged,
    required VoidJsonCallback onFriendsStatusList,
    required VoidJsonCallback onPartyInviteSent,
    required VoidJsonCallback onPartyDeclined,
    required VoidJsonCallback onEmoteReceived,
    required VoidJsonCallback onAchievementUnlocked,
    required VoidJsonCallback onPlayerBotReplaced,
    VoidJsonCallback? onMatchAnnouncement,
    required void Function(String msg) onError,
    void Function()? onConnected,
  }) {
    // Avoid tearing down and re-opening the socket when already connected
    // with the exact same credentials — a redundant reconnect fires an
    // asynchronous disconnect on the old socket that would falsely mark
    // the user offline on the server.
    if (_socket != null &&
        (_socket!.connected || _isConnecting) &&
        _connectedToken == token &&
        _connectedBaseUrl == baseUrl) {
      print('[Socket] Already connected or connecting with same token to $baseUrl, reusing connection');
      return;
    }

    _connectedToken = token;
    _connectedBaseUrl = baseUrl;
    _connectGeneration++;
    _fallbackStage = 0;
    _retryingTransport = false;
    _pendingEmits.clear();

    _openSocketWithStrategy(
      token: token,
      baseUrl: baseUrl,
      onMatchState: onMatchState,
      onMatchCreated: onMatchCreated,
      onQueueJoined: onQueueJoined,
      onQueueCancelled: onQueueCancelled,
      onRoomCreated: onRoomCreated,
      onRoomJoined: onRoomJoined,
      onRoomUpdated: onRoomUpdated,
      onRoomInvited: onRoomInvited,
      onRoomLeft: onRoomLeft,
      onPartyUpdated: onPartyUpdated,
      onPartyInvited: onPartyInvited,
      onRankUpdated: onRankUpdated,
      onFriendStatus: onFriendStatus,
      onFriendsChanged: onFriendsChanged,
      onFriendsStatusList: onFriendsStatusList,
      onPartyInviteSent: onPartyInviteSent,
      onPartyDeclined: onPartyDeclined,
      onEmoteReceived: onEmoteReceived,
      onAchievementUnlocked: onAchievementUnlocked,
      onPlayerBotReplaced: onPlayerBotReplaced,
      onMatchAnnouncement: onMatchAnnouncement,
      onError: onError,
      onConnected: onConnected,
    );
  }

  void _openSocketWithStrategy({
    required String token,
    required String baseUrl,
    required StateCallback onMatchState,
    required VoidJsonCallback onMatchCreated,
    required VoidJsonCallback onQueueJoined,
    required VoidJsonCallback onQueueCancelled,
    required VoidJsonCallback onRoomCreated,
    required VoidJsonCallback onRoomJoined,
    required VoidJsonCallback onRoomUpdated,
    required VoidJsonCallback onRoomInvited,
    required void Function() onRoomLeft,
    required VoidJsonCallback onPartyUpdated,
    required VoidJsonCallback onPartyInvited,
    required VoidJsonCallback onRankUpdated,
    required VoidJsonCallback onFriendStatus,
    required VoidJsonCallback onFriendsChanged,
    required VoidJsonCallback onFriendsStatusList,
    required VoidJsonCallback onPartyInviteSent,
    required VoidJsonCallback onPartyDeclined,
    required VoidJsonCallback onEmoteReceived,
    required VoidJsonCallback onAchievementUnlocked,
    required VoidJsonCallback onPlayerBotReplaced,
    VoidJsonCallback? onMatchAnnouncement,
    required void Function(String msg) onError,
    void Function()? onConnected,
  }) {
    final generation = _connectGeneration;
    _isConnecting = true;
    _socket?.clearListeners();
    _socket?.disconnect();
    _socket?.dispose();

    // Always allocate a brand-new list because socket_io_client 2.x mutates
    // opts['transports'] in place via removeAt(0) when a transport throws,
    // which otherwise leaves the list permanently empty ("No transports available").
    final strategies = _transportStrategies();
    final transports = List<String>.from(strategies[_fallbackStage]);

    _socket = io.io(
      baseUrl,
      io.OptionBuilder()
          .setPath('/socket.io/')
          .setTransports(transports)
          .setAuth({'token': token})
          .setTimeout(20000)
          .setReconnectionAttempts(6)
          .setReconnectionDelay(1200)
          .setReconnectionDelayMax(5000)
          .enableForceNew()
          .disableAutoConnect()
          .enableReconnection()
          .build(),
    );

    void handleTransportFailure(String rawMsg) {
      final lower = rawMsg.toLowerCase();
      final isTransportExhausted = lower.contains('no transport') ||
          lower.contains('transport error') ||
          lower.contains('xhr poll error') ||
          lower.contains('websocket error') ||
          lower.contains('timeout');
      if (isTransportExhausted && _retryingTransport && _connectGeneration == generation) {
        return;
      }
      if (isTransportExhausted &&
          !_retryingTransport &&
          _connectGeneration == generation &&
          _connectedToken == token &&
          _connectedBaseUrl == baseUrl &&
          _fallbackStage < strategies.length - 1) {
        _retryingTransport = true;
        _isConnecting = true;
        _fallbackStage++;
        print('[Socket] Transport issue ($rawMsg) — retrying with strategy ${strategies[_fallbackStage]}');
        Future.delayed(const Duration(milliseconds: 500), () {
          if (_connectGeneration != generation ||
              _connectedToken != token ||
              _connectedBaseUrl != baseUrl) {
            return;
          }
          _retryingTransport = false;
          _openSocketWithStrategy(
            token: token,
            baseUrl: baseUrl,
            onMatchState: onMatchState,
            onMatchCreated: onMatchCreated,
            onQueueJoined: onQueueJoined,
            onQueueCancelled: onQueueCancelled,
            onRoomCreated: onRoomCreated,
            onRoomJoined: onRoomJoined,
            onRoomUpdated: onRoomUpdated,
            onRoomInvited: onRoomInvited,
            onRoomLeft: onRoomLeft,
            onPartyUpdated: onPartyUpdated,
            onPartyInvited: onPartyInvited,
            onRankUpdated: onRankUpdated,
            onFriendStatus: onFriendStatus,
            onFriendsChanged: onFriendsChanged,
            onFriendsStatusList: onFriendsStatusList,
            onPartyInviteSent: onPartyInviteSent,
            onPartyDeclined: onPartyDeclined,
            onEmoteReceived: onEmoteReceived,
            onAchievementUnlocked: onAchievementUnlocked,
            onPlayerBotReplaced: onPlayerBotReplaced,
            onMatchAnnouncement: onMatchAnnouncement,
            onError: onError,
            onConnected: onConnected,
          );
        });
        return;
      }
      _isConnecting = false;
      if (lower.contains('no transport') || isTransportExhausted) {
        onError('Unable to reach game server right now. Check your connection and refresh.');
      } else {
        onError(rawMsg);
      }
    }

    _socket!
      ..on('connect', (_) {
        _fallbackStage = 0;
        _retryingTransport = false;
        _isConnecting = false;
        print('[Socket] Connected to $baseUrl via $transports');
        // Replay any events that were emitted before connection was ready
        if (_pendingEmits.isNotEmpty) {
          print('[Socket] Replaying ${_pendingEmits.length} pending events');
          for (final pending in _pendingEmits) {
            _socket!.emit(pending.event, pending.data);
          }
          _pendingEmits.clear();
        }
        onConnected?.call();
      })
      ..on('connect_error', (err) {
        print('[Socket] Connection error to $baseUrl: $err');
        handleTransportFailure(err.toString());
      })
      ..on('disconnect', (reason) => print('[Socket] Disconnected: $reason'))
      ..on('match:state', (data) {
        print('[Socket] Received match:state');
        onMatchState(_asMap(data));
      })
      ..on('match:created', (data) {
        print('[Socket] Received match:created');
        onMatchCreated(_asMap(data));
      })
      ..on('queue:joined', (data) => onQueueJoined(_asMap(data)))
      ..on('queue:cancelled', (data) => onQueueCancelled(_asMap(data)))
      ..on('room:created', (data) => onRoomCreated(_asMap(data)))
      ..on('room:joined', (data) => onRoomJoined(_asMap(data)))
      ..on('room:updated', (data) => onRoomUpdated(_asMap(data)))
      ..on('room:invited', (data) => onRoomInvited(_asMap(data)))
      ..on('room:left', (_) => onRoomLeft())
      ..on('party:updated', (data) => onPartyUpdated(_asMap(data)))
      ..on('party:invited', (data) => onPartyInvited(_asMap(data)))
      ..on('party:inviteSent', (data) => onPartyInviteSent(_asMap(data)))
      ..on('party:declined', (data) => onPartyDeclined(_asMap(data)))
      ..on('rank:updated', (data) => onRankUpdated(_asMap(data)))
      ..on('friend:status', (data) => onFriendStatus(_asMap(data)))
      ..on('friends:changed', (data) => onFriendsChanged(_asMap(data)))
      // PR-B (F6): the reply to 'friends:status' finally has a
      // listener — previously the client asked for the list and then
      // dropped the answer on the floor.
      ..on('friends:statusList', (data) => onFriendsStatusList(_asMap(data)))
      ..on('emote:received', (data) => onEmoteReceived(_asMap(data)))
      ..on('achievements:unlocked', (data) => onAchievementUnlocked(_asMap(data)))
      ..on('match:playerBotReplaced', (data) => onPlayerBotReplaced(_asMap(data)))
      ..on('match:announcement', (data) => onMatchAnnouncement?.call(_asMap(data)))
      ..on('match:abandoned', (data) {
        final map = _asMap(data);
        final uname = map['username']?.toString() ?? 'A player';
        if (map['ended'] != true) {
          onMatchAnnouncement?.call({'message': '$uname left the game. Bot took over!'});
        }
      })
      ..on('error', (data) {
        final msg = data is Map ? (data['message'] ?? 'Socket error') : data.toString();
        print('[Socket] Socket error: $msg');
        handleTransportFailure(msg.toString());
      });

    print('[Socket] Initiating connect to $baseUrl with $transports');
    _socket!.connect();
  }

  void disconnect() {
    _connectGeneration++;
    _connectedToken = null;
    _connectedBaseUrl = null;
    _retryingTransport = false;
    _isConnecting = false;
    _socket?.clearListeners();
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _pendingEmits.clear();
  }

  // ── Game actions ──────────────────────────────────────────────────────────

  void queueRanked({int mmr = 0}) =>
      _emit('queue:ranked', {'mmr': mmr});

  void startQueueWithBots() =>
      _emit('queue:startBots', {});

  void cancelRankedQueue() => _emit('queue:cancel', {});

  void startOffline(String difficulty) =>
      _emit('bot:offline', {'difficulty': difficulty});

  void leaveMatch() => _emit('match:leave', {});

  void createRoom() => _emit('room:create', {});

  void joinRoom(String code) => _emit('room:join', {'code': code.toUpperCase()});

  void inviteToRoom(String targetUserId, String code) =>
      _emit('room:invite', {'targetUserId': targetUserId, 'code': code.toUpperCase()});

  void leaveRoom() => _emit('room:leave', {});

  void startRoomWithBots(String code) => _emit('room:startWithBots', {'code': code});

  void inviteToParty(String targetUserId) => _emit('party:invite', {'targetUserId': targetUserId});

  void acceptPartyInvite(String partyId) => _emit('party:accept', {'partyId': partyId});

  /// PR-B (F7): declining now tells the server, so the inviter hears
  /// about it and the invite dies. Previously this was local-only.
  void declinePartyInvite(String partyId) => _emit('party:decline', {'partyId': partyId});

  void leaveParty() => _emit('party:leave', {});

  void selectPower(String matchId, String suit) =>
      _emit('power:select', {'matchId': matchId, 'suit': suit});

  void playCard(String matchId, String cardId) =>
      _emit('card:play', {'matchId': matchId, 'cardId': cardId});

  void requestFriendStatuses() => _emit('friends:status', {});

  void sendEmote(String matchId, String emote) =>
      _emit('emote:send', {'matchId': matchId, 'emote': emote});

  // ── Internals ─────────────────────────────────────────────────────────────

  void _emit(String event, Map<String, dynamic> data) {
    if (_socket == null || !_socket!.connected) {
      print('[Socket] Socket not ready, buffering event: $event');
      _pendingEmits.add(_PendingEmit(event, data));
      return;
    }
    print('[Socket] Emitting: $event $data');
    _socket!.emit(event, data);
  }

  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return {};
  }
}

class _PendingEmit {
  final String event;
  final Map<String, dynamic> data;
  _PendingEmit(this.event, this.data);
}
