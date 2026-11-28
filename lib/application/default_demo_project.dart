import 'package:flutter/services.dart';

import '../domain/drawing_hands.dart';
import '../domain/project.dart';
import '../engine/flutter_demo_artwork.dart';
export '../engine/flutter_demo_artwork.dart'
    show dashDemoAsset, flutterDemoAsset, prepareBuiltInArtwork;

const _demoHandAsset = 'wheat-black-fineliner-right-v1';

Future<DoodleProject> createDefaultDemoProject({AssetBundle? assets}) async {
  final handIndex = additionalHands.indexWhere(
    (hand) => hand.asset == _demoHandAsset,
  );
  if (handIndex < 0) {
    throw StateError('The demo drawing hand is missing from the catalog.');
  }
  return DoodleProject(
    title: 'MBSketch — First scene',
    settings: ProjectSettings(hand: 6 + handIndex),
    scenes: [await createFlutterDashScene(assets: assets)],
  );
}
