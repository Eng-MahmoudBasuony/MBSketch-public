import 'package:flutter/services.dart';
import 'package:mbsketch/core/document/domain/project.dart';

/// Frozen sample content for existing behavioral and visual regression fixtures.
Future<DoodleProject> legacyDemoProject() async {
  final svg = await rootBundle.loadString(
    'assets/library/peep-43.svg',
    cache: false,
  );
  return DoodleProject(
    title: 'MBSketch — First scene',
    scenes: [
      Scene(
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
            name: 'Character',
            svg: svg,
            x: 380,
            y: 180,
            width: 220,
            height: 300,
            delay: 1.5,
            duration: 1.5,
          ),
        ],
      ),
    ],
  );
}
