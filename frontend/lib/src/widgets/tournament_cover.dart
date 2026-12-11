import 'package:flutter/widgets.dart';

import 'tournament_cover_asset.dart'
    if (dart.library.js_interop) 'tournament_cover_web.dart' as platform;

class TournamentCover extends StatelessWidget {
  const TournamentCover({super.key});

  @override
  Widget build(BuildContext context) => platform.buildCover();
}
