import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/royal_widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _roomCodeController = TextEditingController();
  bool _showRoomPanel = false;

  @override
  void dispose() {
    _roomCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    if (app.match != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && ModalRoute.of(context)?.settings.name == '/') {
          Navigator.pushNamed(context, '/game');
        }
      });
    }

    if (app.errorMessage != null) {
      final msg = app.errorMessage!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: ArenaColors.danger),
        );
        app.clearError();
      });
    }

    return Scaffold(
      backgroundColor: ArenaColors.ink,
      body: RoyalBackground(
        showDiagonalSplit: true,
        motionIntensity: 0.8,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'CAPTURE TENS',
                                style: ArenaText.display(
                                  size: 32,
                                  weight: FontWeight.w900,
                                  fontStyle: FontStyle.italic,
                                  height: 0.92,
                                ),
                              ),
                              Text(
                                'ARENA',
                                style: ArenaText.display(
                                  size: 32,
                                  weight: FontWeight.w900,
                                  color: ArenaColors.gold,
                                  fontStyle: FontStyle.italic,
                                  height: 0.92,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Profile',
                          onPressed: () => Navigator.pushNamed(context, '/profile'),
                          icon: const Icon(Icons.person, color: ArenaColors.gold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _RankPanel(username: app.username),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ('♥', ArenaColors.ruby),
                        ('♦', ArenaColors.ruby),
                        ('♣', ArenaColors.emerald),
                        ('♠', ArenaColors.gold),
                      ]
                          .map((e) => Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  e.$1,
                                  style: TextStyle(
                                    fontSize: 28,
                                    color: e.$2.withValues(alpha: 0.45),
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                    const Spacer(),
                    if (app.lobbyStatus == LobbyStatus.queuing) ...[
                      _QueueBanner(onCancel: app.leaveMatch),
                      const SizedBox(height: 12),
                    ],
                    if (app.lobbyStatus == LobbyStatus.inRoom && app.roomCode != null) ...[
                      _RoomBanner(code: app.roomCode!),
                      const SizedBox(height: 12),
                    ],
                    if (app.lobbyStatus == LobbyStatus.idle) ...[
                      RoyalGoldButton(
                        label: 'Ranked Match',
                        icon: Icons.military_tech_rounded,
                        onTap: () async {
                          await app.bootGuest();
                          app.queueRanked();
                        },
                      ),
                      const SizedBox(height: 12),
                      RoyalGoldButton(
                        label: 'Hard Bot Match',
                        icon: Icons.smart_toy_rounded,
                        primary: false,
                        onTap: () async {
                          await app.bootGuest();
                          app.startOffline('hard');
                          if (context.mounted) Navigator.pushNamed(context, '/game');
                        },
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _showRoomPanel = !_showRoomPanel),
                        icon: Icon(_showRoomPanel ? Icons.expand_less : Icons.group_add),
                        label: const Text('PRIVATE ROOM'),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        child: _showRoomPanel
                            ? _PrivateRoomPanel(
                                controller: _roomCodeController,
                                onCreate: () async {
                                  await app.bootGuest();
                                  app.createRoom();
                                },
                                onJoin: () async {
                                  final code = _roomCodeController.text.trim();
                                  if (code.isEmpty) return;
                                  await app.bootGuest();
                                  app.joinRoom(code);
                                },
                              )
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: () => Navigator.pushNamed(context, '/replay'),
                        icon: const Icon(Icons.history),
                        label: const Text('Replays'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RankPanel extends StatelessWidget {
  const _RankPanel({this.username});
  final String? username;

  @override
  Widget build(BuildContext context) {
    return RoyalPanel(
      borderRadius: 10,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const Icon(Icons.diamond_rounded, color: ArenaColors.gold, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (username ?? 'Guest').toUpperCase(),
                  style: ArenaText.display(
                    size: 20,
                    fontStyle: FontStyle.italic,
                    color: ArenaColors.cream,
                  ),
                ),
                Text(
                  'Iron III · 0 MMR',
                  style: ArenaText.ui(size: 11.5, color: ArenaColors.creamMuted),
                ),
              ],
            ),
          ),
          Text(
            'SEASON 1',
            style: ArenaText.ui(
              size: 10,
              weight: FontWeight.w700,
              color: ArenaColors.goldSoft,
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueBanner extends StatelessWidget {
  const _QueueBanner({required this.onCancel});
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return RoyalPanel(
      borderRadius: 10,
      accentColor: ArenaColors.emerald,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: ArenaColors.emerald),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Searching for players…',
              style: TextStyle(fontWeight: FontWeight.w700, color: ArenaColors.emerald),
            ),
          ),
          TextButton(onPressed: onCancel, child: const Text('Cancel')),
        ],
      ),
    );
  }
}

class _RoomBanner extends StatelessWidget {
  const _RoomBanner({required this.code});
  final String code;

  @override
  Widget build(BuildContext context) {
    return RoyalPanel(
      borderRadius: 10,
      accentColor: ArenaColors.gold,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const Icon(Icons.meeting_room_rounded, color: ArenaColors.gold, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Share this code with friends',
                  style: ArenaText.ui(size: 11.5, color: ArenaColors.creamMuted),
                ),
                Text(
                  code,
                  style: ArenaText.display(
                    size: 28,
                    letterSpacing: 5,
                    color: ArenaColors.goldHighlight,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
          Text(
            'Waiting…',
            style: ArenaText.ui(size: 11.5, color: ArenaColors.creamMuted),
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
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: RoyalPanel(
        borderRadius: 10,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RoyalGoldButton(
              label: 'Create New Room',
              icon: Icons.add_rounded,
              height: 46,
              onTap: onCreate,
            ),
            const SizedBox(height: 12),
            Row(children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'OR JOIN',
                  style: ArenaText.ui(size: 10, color: ArenaColors.creamMuted),
                ),
              ),
              const Expanded(child: Divider()),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              textCapitalization: TextCapitalization.characters,
              maxLength: 6,
              decoration: const InputDecoration(
                hintText: 'ROOM CODE',
                counterText: '',
              ),
              style: ArenaText.display(size: 22, letterSpacing: 4),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onJoin,
              icon: const Icon(Icons.login_rounded),
              label: const Text('JOIN ROOM'),
            ),
          ],
        ),
      ),
    );
  }
}
