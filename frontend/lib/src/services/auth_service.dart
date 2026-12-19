import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;

import 'package:google_sign_in/google_sign_in.dart';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// How long a GIS prompt (One Tap / FedCM account chooser) may take to
/// resolve.
///
/// Round 3: on an unauthorized origin GIS never fires a prompt moment, so
/// an unbounded wait hangs forever (Round 2 waited 60s with no feedback).
/// 15s is generous — a working chooser appears in ~1s and a player picks
/// within a few seconds — and it bounds every prompt attempt.
const Duration kGooglePromptTimeout = Duration(seconds: 15);

/// Outcome of asking Google for a different account.
enum GoogleSwitchResult {
  /// The chooser produced an account; the confirm dialog follows via the
  /// credential stream.
  picked,

  /// The prompt was suppressed or dismissed — no account was picked.
  suppressed,

  /// The prompt never resolved at all (e.g. the origin is not authorized —
  /// GIS never fires a prompt moment). The player should reload the page:
  /// a hung prompt also wedges the plugin's internal method queue until
  /// reload, so no later Google call can succeed either.
  timedOut,
}

/// Plain-words message for a failed friends HTTP call.
///
/// Friend error paths used to surface the raw `FormatException` from
/// `jsonDecode` whenever the server answered with something that was
/// not JSON (a Render error page, an empty body). Every friend call
/// now goes through this, so the player always sees a sentence —
/// never a stack trace or a raw exception type.
String friendRequestErrorMessage({int? statusCode, String? body, Object? error}) {
  if (error is TimeoutException || error is http.ClientException) {
    return 'Could not reach the server — check your connection and try again.';
  }
  if (error != null) {
    return 'Something went wrong — please try again.';
  }
  if (body != null && body.isNotEmpty) {
    try {
      final decoded = jsonDecode(body);
      final message = decoded is Map ? decoded['error'] : null;
      if (message is String && message.isNotEmpty) return message;
    } catch (_) {
      // Non-JSON body (e.g. an error page): fall through to the
      // status-based message below instead of throwing FormatException.
    }
  }
  switch (statusCode) {
    case 400:
      return 'That did not work — check the details and try again.';
    case 401:
      return 'Your session has expired — please sign in again.';
    case 403:
      return 'You cannot do that with this player.';
    case 404:
      return 'Player not found — check the spelling and try again.';
    case 409:
      return 'That friend request already exists.';
    case 429:
      return 'Too many tries — wait a moment and try again.';
    default:
      if (statusCode != null && statusCode >= 500) {
        return 'The server is having trouble — please try again in a moment.';
      }
      return 'Something went wrong — please try again.';
  }
}

class GuestSession {
  const GuestSession({
    required this.token,
    required this.userId,
    required this.username,
    this.hasChosenUsername = false,
    this.isGuest = false,
  });

  final String token;
  final String userId;
  final String username;

  /// True once the player has picked their own username (PR-C). New
  /// accounts start false and are prompted at first game entry.
  final bool hasChosenUsername;

  /// True for guest (anonymous) accounts, from the server — never
  /// inferred from the username. PR-B (F10): a guest who later picks a
  /// non-"Guest" name must still be a guest, and a Google user must
  /// never be mistaken for one.
  final bool isGuest;
}

class AuthService {
  AuthService({String? baseUrl, http.Client? httpClient})
      : baseUrl = baseUrl ?? 'https://capture-tens-arena.onrender.com',
        _httpClient = httpClient ?? http.Client();

  final String baseUrl;

  /// Injectable HTTP client — only the username endpoints use it, so tests
  /// can fake the backend with package:http/testing's MockClient. The
  /// older methods keep the top-level http calls.
  final http.Client _httpClient;

  // PR-A (G3): ONE shared GoogleSignIn for the whole app, owned here and
  // injected into the web GIS button widget. A second instance would never
  // see the button's credential (it only arrives via this instance's
  // onCurrentUserChanged stream) and would fight over the cached account.
  //
  // Web construction stays client-ID-free: the client ID comes from
  // web/index.html's google-signin-client_id meta tag. The ID is only
  // passed on native, where there is no meta tag to read it from.
  static const String _envClientId =
      String.fromEnvironment('GOOGLE_CLIENT_ID', defaultValue: '');
  static const String _defaultClientId =
      '925721095742-omjs30pn4s3lcag3r8pr5grl514voisn.apps.googleusercontent.com';
  static String get _nativeClientId =>
      _envClientId.isNotEmpty ? _envClientId : _defaultClientId;

  final GoogleSignIn googleSignIn = GoogleSignIn(
    clientId: kIsWeb ? null : _nativeClientId,
    serverClientId: kIsWeb ? null : _nativeClientId,
    scopes: const ['email', 'profile', 'openid'],
  );

  /// Signs the cached Google account out and re-offers the account
  /// chooser, so the player can pick a different Google account instead
  /// of being silently signed into the one the browser last picked.
  ///
  /// Returns [GoogleSwitchResult.picked] if the chooser produced an
  /// account (the confirm dialog then follows via the credential stream),
  /// [GoogleSwitchResult.suppressed] if the prompt was suppressed or
  /// dismissed, and [GoogleSwitchResult.timedOut] if the prompt never
  /// resolved at all — GIS never fires a prompt moment on an unauthorized
  /// origin, so the wait is bounded and the caller can say so instead of
  /// hanging.
  ///
  /// Round 3: Round 2 prompted via signInSilently() with a 60s timeout
  /// and no visible feedback, so the tap looked dead for a full minute on
  /// an unauthorized origin (live test: 3 taps, 5–15s waits, nothing).
  /// The prompt is now bounded to [promptTimeout] and the caller shows
  /// feedback at once. Sign-out itself is also capped (5s per call):
  /// the plugin serializes every GoogleSignIn call through one queue, so
  /// a hung prompt would otherwise wedge signOut/disconnect too.
  Future<GoogleSwitchResult> switchGoogleAccount({
    Duration promptTimeout = kGooglePromptTimeout,
    bool promptChooser = true,
  }) async {
    try {
      await googleSignIn.signOut().timeout(const Duration(seconds: 5));
    } catch (error) {
      debugPrint('AuthService: Google signOut for account switch failed: $error');
    }
    try {
      await googleSignIn.disconnect().timeout(const Duration(seconds: 5));
    } catch (error) {
      debugPrint('AuthService: Google disconnect for account switch failed: $error');
    }
    if (!promptChooser) {
      return GoogleSwitchResult.suppressed;
    }
    try {
      // signInSilently() on web drives the GIS prompt (One Tap / FedCM
      // account chooser). It returns the picked account, or null when the
      // prompt was suppressed or dismissed. reAuthenticate forces a fresh
      // prompt (and a fresh credential-stream event) even for the
      // already-known account — otherwise a second tap would silently
      // return the cached account with no chooser at all.
      final account = await googleSignIn
          .signInSilently(reAuthenticate: true)
          .timeout(promptTimeout);
      return account != null
          ? GoogleSwitchResult.picked
          : GoogleSwitchResult.suppressed;
    } on TimeoutException {
      debugPrint('AuthService: Google account chooser prompt never resolved');
      return GoogleSwitchResult.timedOut;
    } catch (error) {
      debugPrint('AuthService: Google account chooser prompt failed: $error');
      return GoogleSwitchResult.suppressed;
    }
  }

  // Render's free service can take longer than 15 seconds to wake from idle.
  // Allow enough time for the backend cold start before treating login as failed.
  static const Duration _timeout = Duration(seconds: 60);

  Map<String, String> get _defaultHeaders => {};

  Map<String, String> _authHeaders(String token) => {
    'Authorization': 'Bearer $token',
    ..._defaultHeaders,
  };

  Future<GuestSession?> getCachedSession() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString('jwt');
    final cachedUser = prefs.getString('username');
    final cachedId = prefs.getString('userId');
    final cachedHasChosen = prefs.getBool('hasChosenUsername') ?? false;
    final cachedIsGuest = prefs.getBool('isGuest') ??
        (cachedUser != null && cachedUser.toLowerCase().startsWith('guest'));
    if (cached != null && cachedUser != null && cachedId != null) {
      return GuestSession(
        token: cached,
        userId: cachedId,
        username: cachedUser,
        hasChosenUsername: cachedHasChosen,
        isGuest: cachedIsGuest,
      );
    }
    return null;
  }

  Future<GuestSession> guestLogin() async {
    // Return cached token if still valid (simple reuse strategy)
    final cachedSession = await getCachedSession();
    if (cachedSession != null) {
      try {
        final me = await fetchMe(cachedSession.token);
        final user = me['user'] as Map<String, dynamic>?;
        final freshUsername = user?['username'] as String? ?? cachedSession.username;
        final freshHasChosen = user?['hasChosenUsername'] as bool? ?? cachedSession.hasChosenUsername;
        final freshIsGuest = (user?['guest'] == true) ||
            cachedSession.isGuest ||
            freshUsername.toLowerCase().startsWith('guest');
        final freshSession = GuestSession(
          token: cachedSession.token,
          userId: cachedSession.userId,
          username: freshUsername,
          hasChosenUsername: freshHasChosen,
          isGuest: freshIsGuest,
        );
        await saveSession(freshSession);
        return freshSession;
      } catch (_) {
        await clearSession();
      }
    }

    final response = await http.post(
      Uri.parse('$baseUrl/auth/guest'),
      headers: _defaultHeaders,
    ).timeout(_timeout);
    if (response.statusCode >= 400) {
      throw Exception('Guest login failed: ${response.statusCode}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final token = data['token'] as String;
    final user = data['user'] as Map<String, dynamic>;
    final userId = user['id'] as String;
    final username = user['username'] as String;
    final hasChosenUsername = user['hasChosenUsername'] as bool? ?? false;
    final isGuest = user['guest'] == true || username.toLowerCase().startsWith('guest');

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jwt', token);
    await prefs.setString('userId', userId);
    await prefs.setString('username', username);
    await prefs.setBool('hasChosenUsername', hasChosenUsername);
    await prefs.setBool('isGuest', isGuest);

    return GuestSession(
      token: token,
      userId: userId,
      username: username,
      hasChosenUsername: hasChosenUsername,
      isGuest: isGuest,
    );
  }

  /// Saves a session issued after login (used when a username claim returns
  /// a fresh JWT — the new token replaces the old one everywhere).
  Future<void> saveSession(GuestSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jwt', session.token);
    await prefs.setString('userId', session.userId);
    await prefs.setString('username', session.username);
    await prefs.setBool('hasChosenUsername', session.hasChosenUsername);
    await prefs.setBool('isGuest', session.isGuest);
  }

  /// PR-C: is this username free? Answered live as the player types.
  /// Returns the server's answer verbatim: {available, reason, message,
  /// suggestions}. Throws a plain-words Exception on transport failure.
  Future<Map<String, dynamic>> checkUsernameAvailability(String token, String username) async {
    final response = await _httpClient.get(
      Uri.parse('$baseUrl/users/username/available').replace(queryParameters: {'username': username.trim()}),
      headers: _authHeaders(token),
    ).timeout(_timeout);
    if (response.statusCode >= 400) {
      throw Exception('Could not check that name. Try again.');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// PR-C: claim a username, exactly once per account. Returns the fresh
  /// session (new JWT carrying the new name). Throws a plain-words
  /// Exception with the server's message on failure.
  Future<GuestSession> claimUsername(String token, String username) async {
    final response = await _httpClient.post(
      Uri.parse('$baseUrl/users/username/claim'),
      headers: {
        'Content-Type': 'application/json',
        ..._authHeaders(token),
      },
      body: jsonEncode({'username': username.trim()}),
    ).timeout(_timeout);
    if (response.statusCode >= 400) {
      final msg = _errorMessage(response.body, 'Could not save that name. Try again.');
      throw Exception(msg);
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final newToken = data['token'] as String;
    final user = data['user'] as Map<String, dynamic>;
    final session = GuestSession(
      token: newToken,
      userId: user['id'] as String,
      username: user['username'] as String,
      hasChosenUsername: true,
      isGuest: user['guest'] == true,
    );
    await saveSession(session);
    return session;
  }

  /// Changes an existing username. Same validation and uniqueness rules
  /// as claimUsername, but only works for players who already have a name.
  Future<GuestSession> changeUsername(String token, String username) async {
    final response = await _httpClient.post(
      Uri.parse('$baseUrl/users/username/change'),
      headers: {
        'Content-Type': 'application/json',
        ..._authHeaders(token),
      },
      body: jsonEncode({'username': username.trim()}),
    ).timeout(_timeout);
    if (response.statusCode >= 400) {
      final msg = _errorMessage(response.body, 'Could not change your name. Try again.');
      throw Exception(msg);
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final newToken = data['token'] as String;
    final user = data['user'] as Map<String, dynamic>;
    final session = GuestSession(
      token: newToken,
      userId: user['id'] as String,
      username: user['username'] as String,
      hasChosenUsername: true,
      isGuest: user['guest'] == true,
    );
    await saveSession(session);
    return session;
  }

  String _errorMessage(String body, String fallback) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic> && decoded['error'] is String) {
        return decoded['error'] as String;
      }
    } catch (_) {}
    return fallback;
  }

  Future<GuestSession> googleLogin() async {
    // Web must use the Google Identity Services button widget. This method is
    // retained for native platforms; serverClientId is not supported on web.
    // It uses the shared instance (PR-A G3): a fresh per-call instance
    // would not share the cached account with the rest of the app.
    final account = await googleSignIn.signIn();
    if (account == null) throw Exception('Google Sign-In aborted');

    final auth = await account.authentication;
    final idToken = auth.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw Exception(
        'Google Sign-In did not return an ID token. Check your OAuth client configuration.',
      );
    }

    return googleLoginWithIdToken(
      idToken,
      username: account.displayName ?? account.email.split('@').first,
    );
  }

  /// Exchanges a Google ID token for the game's own JWT session.
  ///
  /// This is used by the web-only GIS button as well as native Google login.
  Future<GuestSession> googleLoginWithIdToken(
    String idToken, {
    String? username,
  }) async {
    if (idToken.trim().isEmpty) {
      throw Exception('Google Sign-In returned an empty ID token.');
    }

    final requestedName = username?.trim();
    // Truncate safely by UTF-16 code units so emoji names never exceed the
    // backend's 24-char limit or split a surrogate pair.
    String safeName = requestedName == null || requestedName.isEmpty
        ? 'Player'
        : _truncateUtf16(requestedName, 24);
    if (safeName.isEmpty) safeName = 'Player';

    final response = await http.post(
      Uri.parse('$baseUrl/auth/google'),
      headers: {
        'Content-Type': 'application/json',
        ..._defaultHeaders,
      },
      body: jsonEncode({
        'idToken': idToken,
        'username': safeName,
      }),
    ).timeout(_timeout);
    if (response.statusCode >= 400) {
      throw Exception('Google login failed: ${response.statusCode} - ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final token = data['token'] as String;
    final user = data['user'] as Map<String, dynamic>;
    final userId = user['id'] as String;
    final savedUsername = user['username'] as String;
    final hasChosenUsername = user['hasChosenUsername'] as bool? ?? false;

    final session = GuestSession(
      token: token,
      userId: userId,
      username: savedUsername,
      hasChosenUsername: hasChosenUsername,
      isGuest: user['guest'] == true,
    );
    await saveSession(session);
    return session;
  }

  Future<Map<String, dynamic>> fetchMe(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/users/me'),
      headers: _authHeaders(token),
    ).timeout(_timeout);
    if (response.statusCode >= 400) throw Exception('Failed to fetch profile');
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Reads a JSON object body, or throws a plain-words error instead
  /// of a raw FormatException when the server answered with something
  /// that is not JSON. PR-B (F8).
  Map<String, dynamic> _decodeJsonMap(String body) {
    try {
      return jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('The server sent a reply we could not read — please try again.');
    }
  }

  /// Runs a friends HTTP call and maps every failure — HTTP error,
  /// unreadable body, timeout, lost connection — to a plain-words
  /// message. PR-B (F8): callers used to get the raw FormatException.
  Future<http.Response> _friendsCall(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(_timeout);
    } on TimeoutException {
      throw Exception(friendRequestErrorMessage(error: TimeoutException('friends call timed out')));
    } on http.ClientException {
      throw Exception(friendRequestErrorMessage(error: http.ClientException('friends call failed')));
    } catch (e) {
      throw Exception(friendRequestErrorMessage(error: e));
    }
  }

  Future<List<Map<String, dynamic>>> fetchFriends(String token) async {
    final response = await _friendsCall(() => http.get(
      Uri.parse('$baseUrl/users/friends'),
      headers: _authHeaders(token),
    ));
    if (response.statusCode >= 400) {
      throw Exception(friendRequestErrorMessage(statusCode: response.statusCode, body: response.body));
    }
    final data = _decodeJsonMap(response.body);
    return List<Map<String, dynamic>>.from(data['friends']);
  }

  /// Exact-username lookup for the send-request confirm step.
  /// Returns every account whose username matches exactly
  /// (case-insensitive) — usually zero or one; more than one when
  /// duplicate usernames exist, so the player can pick the right one.
  /// PR-B (F2/F3).
  Future<List<Map<String, dynamic>>> lookupUsers(String token, String username) async {
    final response = await _friendsCall(() => http.get(
      Uri.parse('$baseUrl/users/lookup').replace(queryParameters: {'username': username}),
      headers: _authHeaders(token),
    ));
    if (response.statusCode >= 400) {
      throw Exception(friendRequestErrorMessage(statusCode: response.statusCode, body: response.body));
    }
    final data = _decodeJsonMap(response.body);
    return List<Map<String, dynamic>>.from(data['users']);
  }

  Future<void> sendFriendRequest(String token, String username, {String? userId}) async {
    final response = await _friendsCall(() => http.post(
      Uri.parse('$baseUrl/users/friends/request'),
      headers: {
        'Content-Type': 'application/json',
        ..._authHeaders(token),
      },
      // PR-B (F2/F3): send to the exact account the player confirmed.
      // userId wins when given; the bare username path is only a
      // fallback for older clients.
      body: jsonEncode({
        'username': username,
        if (userId != null && userId.isNotEmpty) 'userId': userId,
      }),
    ));
    if (response.statusCode >= 400) {
      throw Exception(friendRequestErrorMessage(statusCode: response.statusCode, body: response.body));
    }
  }

  Future<void> acceptFriendRequest(String token, String friendId) async {
    final response = await _friendsCall(() => http.post(
      Uri.parse('$baseUrl/users/friends/accept'),
      headers: {
        'Content-Type': 'application/json',
        ..._authHeaders(token),
      },
      body: jsonEncode({'friendId': friendId}),
    ));
    if (response.statusCode >= 400) {
      throw Exception(friendRequestErrorMessage(statusCode: response.statusCode, body: response.body));
    }
  }

  Future<void> removeFriend(String token, String friendId) async {
    final response = await _friendsCall(() => http.delete(
      Uri.parse('$baseUrl/users/friends/$friendId'),
      headers: _authHeaders(token),
    ));
    if (response.statusCode >= 400) {
      throw Exception(friendRequestErrorMessage(statusCode: response.statusCode, body: response.body));
    }
  }

  Future<List<Map<String, dynamic>>> searchUsers(String token, String query) async {
    final response = await _friendsCall(() => http.get(
      Uri.parse('$baseUrl/users/search').replace(queryParameters: {'q': query}),
      headers: _authHeaders(token),
    ));
    if (response.statusCode >= 400) {
      throw Exception(friendRequestErrorMessage(statusCode: response.statusCode, body: response.body));
    }
    final data = _decodeJsonMap(response.body);
    return List<Map<String, dynamic>>.from(data['users']);
  }

  String _truncateUtf16(String input, int maxCodeUnits) {
    if (input.length <= maxCodeUnits) return input;
    var end = maxCodeUnits;
    if (end > 0) {
      final code = input.codeUnitAt(end - 1);
      // Do not leave a dangling high surrogate.
      if (code >= 0xD800 && code <= 0xDBFF) end--;
    }
    return input.substring(0, end).trim();
  }

  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt');
    await prefs.remove('userId');
    await prefs.remove('username');
    await prefs.remove('hasChosenUsername');
    await prefs.remove('isGuest');
  }

  Future<List<Map<String, dynamic>>> fetchAchievements(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/users/achievements'),
      headers: _authHeaders(token),
    ).timeout(_timeout);
    if (response.statusCode >= 400) throw Exception('Failed to fetch achievements');
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return List<Map<String, dynamic>>.from(data['achievements']);
  }
}
