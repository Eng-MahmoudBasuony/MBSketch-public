part of 'export_verification.dart';

const _width = 80, _height = 46, _pixels = _width * _height;

double _difference(Uint8List a, Uint8List b) {
  int sum = 0;
  for (int i = 0; i < _pixels; i++) {
    sum += (a[i] - b[i]).abs();
  }
  return sum / _pixels;
}

Future<Uint8List> _render(
  DoodleRenderer renderer,
  ProjectPlan plan,
  ExportSample sample,
) async {
  final frame = await renderer.frame(
    plan,
    sample.time,
    hideHand: sample.hideHand,
    exportSample: sample,
  );
  try {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImageRect(
      frame,
      ui.Rect.fromLTWH(0, 0, frame.width.toDouble(), frame.height.toDouble()),
      const ui.Rect.fromLTWH(0, 0, _width * 1.0, _height * 1.0),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    try {
      final thumbnail = await picture.toImage(_width, _height);
      try {
        final data = (await thumbnail.toByteData())!;
        return Uint8List.fromList(
          List.generate(_pixels, (i) {
            final offset = i * 4;
            return (.299 * data.getUint8(offset) +
                    .587 * data.getUint8(offset + 1) +
                    .114 * data.getUint8(offset + 2))
                .round();
          }),
        );
      } finally {
        thumbnail.dispose();
      }
    } finally {
      picture.dispose();
    }
  } finally {
    frame.dispose();
  }
}

extension _PictureChecks on _Report {
  Future<void> pictures(
    File frames,
    DoodleRenderer renderer,
    bool Function() current,
  ) async {
    final length = await frames.length();
    decoded = length ~/ _pixels;
    if (decoded != expected || length % _pixels != 0) {
      warn('frameCountMismatch');
    }
    final samples = exportSamples(plan);
    final probes = <int>{};
    for (final clock in plan.exportClock.scenes) {
      for (final fraction in [.25, .5, .75, 1.0]) {
        probes.add(
          clock.contentStartFrame +
              ((clock.contentFrames - 1) * fraction).round(),
        );
      }
    }
    final blank = Uint8List(_pixels);
    final file = await frames.open();
    try {
      Uint8List? prior, priorReference;
      int? previousScene;
      var wasBlack = false, stationary = 0;
      // Batched reads bound memory independently of video duration.
      for (var first = 0; first < math.min(decoded, expected); first += 32) {
        if (!current()) throw const _Stale();
        final block = await file.read(32 * _pixels);
        for (
          var j = 0;
          j < block.length ~/ _pixels && first + j < expected;
          j++
        ) {
          final i = first + j, sample = samples[i];
          final data = Uint8List.sublistView(
            block,
            j * _pixels,
            (j + 1) * _pixels,
          );
          final black = _difference(data, blank) < 3;
          final same = prior != null && previousScene == sample.sceneIndex;
          stationary = same && _difference(data, prior) < .06
              ? stationary + 1
              : 0;
          final checkFreeze = stationary >= fps.round();
          final checkBlack = black && !wasBlack;
          if (!same) priorReference = null;
          prior = data;
          wasBlack = black;
          previousScene = sample.sceneIndex;
          if (!checkFreeze && !checkBlack && !probes.contains(i) && same) {
            continue;
          }
          if (!current()) throw const _Stale();
          final reference = await _render(renderer, plan, sample);
          compared++;
          final error = _difference(reference, data);
          void issue(String code) =>
              warn(code, seconds: i / fps, scene: sample.sceneIndex! + 1);
          if (black && _difference(reference, blank) > 12) {
            issue('unexpectedBlack');
          } else if (checkFreeze &&
              priorReference != null &&
              _difference(priorReference, reference) > 4 &&
              error > 4) {
            issue('unexpectedFreeze');
          } else if (error > 10) {
            issue('previewMismatch');
          }
          priorReference = reference;
          if (checkFreeze) stationary = 0;
        }
      }
    } finally {
      await file.close();
    }
  }
}
