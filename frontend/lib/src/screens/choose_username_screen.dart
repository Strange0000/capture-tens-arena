import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/choose_username_form.dart';
import '../widgets/royal_widgets.dart';

/// Full-screen "Choose your username" page, pushed as a Navigator route
/// (/choose-username) from AppState._startGame.
///
/// It MUST be a Navigator route — not a widget in MaterialApp.builder —
/// because on Flutter web a TextField must live inside the Navigator's
/// subtree to receive keystrokes.
class ChooseUsernameScreen extends StatelessWidget {
  const ChooseUsernameScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: ArenaColors.ink,
        body: RoyalBackground(
          child: SafeArea(
            child: ChooseUsernameForm(
              currentUsername: app.username,
              isGuest: app.isGuest,
              onCheckAvailability: app.checkUsernameAvailability,
              onClaim: app.claimUsername,
            ),
          ),
        ),
      ),
    );
  }
}
