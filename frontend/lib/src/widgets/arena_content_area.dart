import 'package:flutter/material.dart';

/// Keep reading and navigation controls within reach on wide displays.
class ArenaContentArea extends StatelessWidget {
  const ArenaContentArea({super.key, required this.child, this.maxWidth = 960});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: SizedBox.expand(child: child),
        ),
      ),
    );
  }
}
