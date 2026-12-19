import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'state/app_state.dart';

import 'screens/choose_username_screen.dart';
import 'screens/game_screen.dart';
import 'screens/lobby_screen.dart';
import 'screens/login_screen.dart';
import 'screens/matchmaking_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/replay_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/achievements_screen.dart';
import 'screens/tutorial_screen.dart';
import 'services/audio_service.dart';
import 'theme.dart';

/// Global navigator key so AppState can push / pop the username route
/// without needing a BuildContext. Only used for the username chooser
/// navigation — every other screen still navigates via
/// Navigator.of(context) from widget code.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class CaptureTensApp extends StatelessWidget {
  const CaptureTensApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Capture Tens Arena',
      theme: buildArenaTheme(),
      navigatorKey: appNavigatorKey,
      builder: (context, child) {
        // The Navigator (child) must ALWAYS be in the tree. On Flutter
        // web the Navigator owns the FocusScope and text-input bridge
        // that connects the browser's hidden <input> element to Flutter
        // TextEditingControllers. Any widget with a TextField must live
        // INSIDE the Navigator subtree — otherwise the field renders
        // visually but keystrokes never reach the controller (txt=""
        // in the debug readout while the box shows typed text). That is
        // why the username chooser is now a proper route inside the
        // Navigator (/choose-username), not a widget in this builder.
        return _GlobalClickFeedback(
          child: Stack(
            children: [
              if (child != null) child,
              const _AchievementToaster(),
            ],
          ),
        );
      },
      initialRoute: '/',
      onGenerateRoute: (settings) {
        final routes = <String, WidgetBuilder>{
          '/': (_) => const LoginScreen(),
          '/lobby': (_) => const LobbyScreen(),
          '/game': (_) => const GameScreen(),
          '/choose-username': (_) => const ChooseUsernameScreen(),
          '/matchmaking': (_) => const MatchmakingScreen(),
          '/profile': (_) => const ProfileScreen(),
          '/replay': (_) => const ReplayScreen(),
          '/settings': (_) => const SettingsScreen(),
          '/achievements': (_) => const AchievementsScreen(),
          '/tutorial': (_) => const TutorialScreen(),
        };

        final builder = routes[settings.name];
        if (builder == null) {
          return MaterialPageRoute(
            builder: (_) => const LoginScreen(),
            settings: settings,
          );
        }

        // Game screen gets a slide-up transition
        if (settings.name == '/game') {
          return PageRouteBuilder(
            settings: settings,
            pageBuilder: (context, animation, secondaryAnimation) =>
                builder(context),
            transitionDuration: const Duration(milliseconds: 500),
            reverseTransitionDuration: const Duration(milliseconds: 400),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              final curved = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              );
              return SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.15),
                  end: Offset.zero,
                ).animate(curved),
                child: FadeTransition(
                  opacity: curved,
                  child: child,
                ),
              );
            },
          );
        }

        // Default transitions with fade
        return PageRouteBuilder(
          settings: settings,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionDuration: const Duration(milliseconds: 400),
          transitionsBuilder:
              (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOut,
              ),
              child: child,
            );
          },
        );
      },
    );
  }
}

class _AchievementToaster extends StatefulWidget {
  const _AchievementToaster();
  @override
  State<_AchievementToaster> createState() => _AchievementToasterState();
}

class _AchievementToasterState extends State<_AchievementToaster> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _slideAnim;
  Map<String, dynamic>? _currentAchievement;
  bool _isShowing = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _slideAnim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    
    if (app.pendingAchievements.isNotEmpty && !_isShowing) {
      _isShowing = true;
      _currentAchievement = app.pendingAchievements.first;
      _ctrl.forward();
      
      Future.delayed(const Duration(seconds: 4), () {
        if (!mounted) return;
        _ctrl.reverse().then((_) {
          if (!mounted) return;
          app.dismissAchievement();
          _isShowing = false;
        });
      });
    }

    if (_currentAchievement == null) return const SizedBox.shrink();

    return Positioned(
      top: 50,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: Material(
          color: Colors.transparent,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -1.5),
              end: Offset.zero,
            ).animate(_slideAnim),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 400),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      ArenaColors.panelElevated.withValues(alpha: 0.96),
                      ArenaColors.panel.withValues(alpha: 0.96),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: ArenaColors.gold.withValues(alpha: 0.6),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: ArenaColors.gold.withValues(alpha: 0.24),
                      blurRadius: 24,
                      spreadRadius: 1,
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.55),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: ArenaColors.gold.withValues(alpha: 0.14),
                        border: Border.all(
                          color: ArenaColors.gold.withValues(alpha: 0.45),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _currentAchievement!['icon'] as String? ?? '🏆',
                        style: const TextStyle(fontSize: 26),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Achievement unlocked',
                            style: ArenaText.ui(
                              color: ArenaColors.goldSoft,
                              weight: FontWeight.w800,
                              size: 11,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _currentAchievement!['name'] as String? ?? 'Unknown',
                            style: ArenaText.display(
                              color: ArenaColors.cream,
                              weight: FontWeight.w800,
                              size: 16,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _currentAchievement!['description'] as String? ?? '',
                            style: ArenaText.ui(
                              color: ArenaColors.creamMuted,
                              size: 12.5,
                              weight: FontWeight.w500,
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
      ),
    );
  }
}

class _GlobalClickFeedback extends StatefulWidget {
  const _GlobalClickFeedback({required this.child});
  final Widget child;

  @override
  State<_GlobalClickFeedback> createState() => _GlobalClickFeedbackState();
}

class _GlobalClickFeedbackState extends State<_GlobalClickFeedback> {
  int _lastClick = 0;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - _lastClick > 120) {
          _lastClick = now;
          AudioService.instance.playButtonTap();
          AudioService.instance.hapticSelection();
        }
      },
      child: widget.child,
    );
  }
}
