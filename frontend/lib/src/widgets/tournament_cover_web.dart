import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

// Let the browser decode the JPEG directly, including on CPU-only renderers.
Widget buildCover() => IgnorePointer(
      child: HtmlElementView.fromTagName(
        tagName: 'img',
        onElementCreated: (element) {
          final image = element as web.HTMLImageElement;
          image.alt = '';
          image.draggable = false;
          image.style
            ..width = '100%'
            ..height = '100%'
            ..objectFit = 'cover'
            ..pointerEvents = 'none';
          image.src = 'assets/assets/images/tournament_cover.jpg';
        },
      ),
    );
