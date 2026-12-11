import 'package:flutter/widgets.dart';

Widget buildCover() => Image.asset(
      'assets/images/tournament_cover.jpg',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
