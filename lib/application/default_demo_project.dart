import 'package:flutter/services.dart';

import '../domain/project.dart';
import '../engine/flutter_demo_artwork.dart';
export '../engine/flutter_demo_artwork.dart'
    show dashDemoAsset, flutterDemoAsset, prepareBuiltInArtwork;

Future<DoodleProject> createDefaultDemoProject({AssetBundle? assets}) async =>
    DoodleProject(
      title: 'MBSketch — First scene',
      scenes: [await createFlutterDashScene(assets: assets)],
    );
