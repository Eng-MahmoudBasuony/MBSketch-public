"""Generate/run a bounded renderer extraction CPU comparison from preserved source.

Uses the exact pre-feature source snapshot and current shared artwork/timeline.
This is command-recording CPU evidence, not native UI frame-time qualification.
Run after other builds/tests finish. Outputs remain private ignored artifacts.
"""
import argparse
import hashlib
import json
import posixpath
import re
from pathlib import Path
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[2]
DART = r'''
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart' as current;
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


def prepare_renderer(archive, output):
    """Rebind frozen Dart imports while retaining original archive keys/hashes."""
    manifest = json.loads((archive.parent / 'manifest.json').read_text())
    prepared = {}
    source_hashes = {}
    directive = re.compile(r"(?m)^(import\s+['\"])([^'\"]+)(['\"][^;]*;)")

    def source_member(packed, key):
        matches = [name for name in packed.namelist() if name == key or name.endswith('/' + key)]
        if len(matches) != 1:
            raise ValueError('Missing or ambiguous archived renderer dependency: ' + key)
        data = packed.read(matches[0])
        digest = hashlib.sha256(data).hexdigest()
        if manifest['files'].get(key) != digest:
            raise ValueError('Frozen renderer hash mismatch: ' + key)
        source_hashes[key] = digest
        return data.decode('utf-8')

    def current_member(key):
        if key.startswith('lib/domain/'):
            return 'lib/core/document/domain/' + key[len('lib/domain/'):]
        if key.startswith('lib/engine/'):
            return 'lib/core/rendering/' + key[len('lib/engine/'):]
        if key == 'lib/infrastructure/personal_brand_assets.dart':
            return 'lib/core/rendering/assets/personal_brand_assets.dart'
        return key

    with zipfile.ZipFile(archive) as packed:
        def prepare(key):
            filename = 'before_' + Path(key).name
            if filename in prepared:
                return filename
            original = source_member(packed, key)
            prepared[filename] = None  # Detect cycles without rewriting bodies.

            def rebind(match):
                uri = match[2]
                if ':' in uri:
                    return match[0]
                dependency = posixpath.normpath(posixpath.join(posixpath.dirname(key), uri))
                if not dependency.startswith('lib/'):
                    raise ValueError('Archived renderer dependency escapes lib: ' + uri)
                current = current_member(dependency)
                if (ROOT / current).is_file():
                    binding = 'package:mbsketch/' + current[len('lib/'):]
                elif dependency in manifest['files']:
                    binding = prepare(dependency)
                else:
                    raise ValueError('Missing current renderer dependency: ' + current)
                return match[1] + binding + match[3]

            prepared[filename] = directive.sub(rebind, original)
            return filename
        prepare('lib/engine/renderer.dart')
    # Reject every bad source/dependency before writing any generated Dart.
    for name, source in prepared.items():
        (output / name).write_text(source)
    renderer = ROOT / 'lib/core/rendering/renderer.dart'
    parts = re.findall(r"""(?m)^part ['"]([a-zA-Z0-9_]+[.]dart)['"];""", renderer.read_text())
    return {
        'baselineRendererSha256': source_hashes['lib/engine/renderer.dart'],
        'baselineSourceHashes': source_hashes,
        'currentRendererSha256': hashlib.sha256(renderer.read_bytes()).hexdigest(),
        'currentRendererPartHashes': {
            name: hashlib.sha256(renderer.with_name(name).read_bytes()).hexdigest()
            for name in parts
        },
        'qualification': 'same prepared plans and store; alternating order after warmup',
    }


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
    provenance = prepare_renderer(archive, output)
    (output / 'benchmark_test.dart').write_text(DART.replace('__OUTPUT__', str(output / 'results.json')))
    (output / 'provenance.json').write_text(json.dumps(provenance, indent=2) + '\n')
    if not args.generate_only:
        subprocess.run(['flutter', 'test', '--no-pub', str(output / 'benchmark_test.dart')], cwd=ROOT, check=True)


if __name__ == '__main__':
    main()
