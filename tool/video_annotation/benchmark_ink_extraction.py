"""Generate/run a bounded renderer extraction CPU comparison from preserved source.

Uses the exact pre-feature source snapshot and current shared artwork/timeline.
This is command-recording CPU evidence, not native UI frame-time qualification.
Run after other builds/tests finish. Outputs remain private ignored artifacts.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[2]
DART = r'''
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/domain/project.dart';
import 'package:mbsketch/engine/artwork.dart';
import 'package:mbsketch/engine/timeline.dart';
import 'package:mbsketch/engine/renderer.dart' as current;
import 'before_renderer.dart' as before;
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('matched renderer command preparation only', () async {
    final results = <String, dynamic>{};
    for (final count in [20, 200]) {
      final store = ArtworkStore();
      try {
        final settings = const ProjectSettings(hand: 4);
        final scene = Scene(id: 'fixture', graphics: [for (var i = 0; i < count; i++)
          Graphic(id: 'fixture-$i', x: (i % 16) * 55.0, y: (i ~/ 16) * 35.0,
            width: 50, height: 30, duration: .02,
            svg: '<svg xmlns="http://www.w3.org/2000/svg" width="50" height="30"><path d="M2 2H48V28H2Z" fill="white" stroke="black"/><path d="M8 10H40M8 20H30" fill="none" stroke="#2458c8" stroke-width="2"/></svg>')]);
        final plan = await ScenePlan.build(scene, settings, store);
        final oldRenderer = before.DoodleRenderer(store), newRenderer = current.DoodleRenderer(store);
        final oldSamples = <int>[], newSamples = <int>[];
        int measure(void Function(ui.Canvas, double) paint, double time) {
          final recorder = ui.PictureRecorder(); final canvas = ui.Canvas(recorder);
          final watch = Stopwatch()..start(); paint(canvas, time); watch.stop();
          recorder.endRecording().dispose(); return watch.elapsedMicroseconds;
        }
        void oldPaint(ui.Canvas canvas, double time) => oldRenderer.paintScene(canvas, settings, plan, time);
        void newPaint(ui.Canvas canvas, double time) => newRenderer.paintScene(canvas, settings, plan, time);
        for (var i = 0; i < 60; i++) { measure(oldPaint, plan.duration); measure(newPaint, plan.duration); }
        for (var i = 0; i < 600; i++) {
          final time = plan.duration * (i % 100) / 99;
          if (i.isEven) { oldSamples.add(measure(oldPaint, time)); newSamples.add(measure(newPaint, time)); }
          else { newSamples.add(measure(newPaint, time)); oldSamples.add(measure(oldPaint, time)); }
        }
        Map<String, dynamic> stats(List<int> raw) {
          final sorted = [...raw]..sort();
          int percentile(double fraction) => sorted[((sorted.length - 1) * fraction).ceil()];
          return {'p50Us': percentile(.5), 'p95Us': percentile(.95), 'p99Us': percentile(.99), 'maxUs': sorted.last, 'samplesUs': raw};
        }
        results['$count'] = {'before': stats(oldSamples), 'after': stats(newSamples)};
      } finally { await store.dispose(); }
    }
    await File('__OUTPUT__').writeAsString(const JsonEncoder.withIndent('  ').convert({
      'qualification': 'Matched warmed command-recording CPU only, no GPU/native interaction/frame-time/memory acceptance',
      'workloads': results,
    }));
  });
}
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--generate-only', action='store_true')
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        parser.error('Use a fresh private output directory.')
    output.mkdir(parents=True)
    archive = ROOT / 'artifacts/video-annotation/baseline/source-before.zip'
    with zipfile.ZipFile(archive) as source:
        name = next(n for n in source.namelist() if n.endswith('lib/engine/renderer.dart'))
        old = source.read(name).decode()
    manifest = json.loads((archive.parent / 'manifest.json').read_text())
    assert hashlib.sha256(old.encode()).hexdigest() == manifest['files']['lib/engine/renderer.dart']
    before = old.replace("'../domain/", "'package:mbsketch/domain/")
    for file in (ROOT / 'lib/engine').glob('*.dart'):
        before = before.replace(f"'{file.name}'", f"'package:mbsketch/engine/{file.name}'")
    (output / 'before_renderer.dart').write_text(before)
    (output / 'benchmark_test.dart').write_text(DART.replace('__OUTPUT__', str(output / 'results.json')))
    (output / 'provenance.json').write_text(json.dumps({
        'baselineRendererSha256': manifest['files']['lib/engine/renderer.dart'],
        'currentRendererSha256': hashlib.sha256((ROOT / 'lib/engine/renderer.dart').read_bytes()).hexdigest(),
        'qualification': 'same prepared plans and store; alternating order after warmup',
    }, indent=2) + '\n')
    if not args.generate_only:
        subprocess.run(['flutter', 'test', '--no-pub', str(output / 'benchmark_test.dart')], cwd=ROOT, check=True)


if __name__ == '__main__':
    main()
