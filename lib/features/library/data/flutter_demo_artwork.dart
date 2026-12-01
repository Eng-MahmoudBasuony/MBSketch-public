import 'package:flutter/services.dart';
import 'package:xml/xml.dart';

import '../../../core/document/domain/project.dart';
import '../../../core/rendering/local_trace_svg.dart';

const dashDemoAsset = 'assets/library/flutter-dash.svg';
const flutterDemoAsset = 'assets/library/flutter-logomark.svg';

/// Original vector paint and contours share a viewport. The upstream asset is
/// never rewritten; only this document's animation metadata is added.
String prepareBuiltInArtwork(String source, Map<String, dynamic> item) {
  if (item['reveal'] != contourPaintReveal) return source;
  final document = XmlDocument.parse(source);
  final root = document.rootElement;
  root.setAttribute('data-mbsketch-reveal', contourPaintReveal);
  return document.toXmlString();
}

/// Independent editable graphics: no merged bitmap, generated trace or branding
/// overlay. Source colors, paths, gradients and transparency remain intact.
Future<Scene> createFlutterDashScene({AssetBundle? assets}) async {
  final bundle = assets ?? rootBundle;
  final sources = await Future.wait([
    bundle.loadString(dashDemoAsset),
    bundle.loadString(flutterDemoAsset),
  ]);
  return Scene(
    name: 'Flutter + Dash',
    graphics: [
      Graphic(
        name: 'Your Title Here',
        text: 'Your Title Here',
        x: 260,
        y: 60,
        width: 430,
        height: 56,
        fontSize: 40,
        duration: 1,
      ),
      Graphic(
        name: 'Dash',
        svg: prepareBuiltInArtwork(sources[0], const {
          'reveal': contourPaintReveal,
        }),
        x: 180,
        y: 180,
        width: 300,
        height: 300,
        delay: .3,
        duration: 2.4,
      ),
      Graphic(
        name: 'Flutter logo',
        svg: prepareBuiltInArtwork(sources[1], const {
          'reveal': contourPaintReveal,
        }),
        x: 570,
        y: 190,
        width: 226.15,
        height: 280,
        delay: .3,
        duration: 2,
      ),
    ],
  );
}
