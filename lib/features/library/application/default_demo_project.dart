import 'package:flutter/services.dart';

import '../../../core/document/domain/drawing_hands.dart';
import '../../../core/document/domain/project.dart';
import '../data/flutter_demo_artwork.dart';
export '../data/flutter_demo_artwork.dart'
    show dashDemoAsset, flutterDemoAsset, prepareBuiltInArtwork;

const _demoHandAsset = 'wheat-black-fineliner-right-v1';

Future<DoodleProject> createDefaultDemoProject({AssetBundle? assets}) async {
  final handIndex = additionalHands.indexWhere(
    (hand) => hand.asset == _demoHandAsset,
  );
  if (handIndex < 0) {
    throw StateError('The demo drawing hand is missing from the catalog.');
  }
  final demo = DoodleProject(
    title: 'MBSketch — First scene',
    scenes: [await createFlutterDashScene(assets: assets)],
  );
  return demo.copyWith(settings: demo.settings.copyWith(hand: 6 + handIndex));
}
