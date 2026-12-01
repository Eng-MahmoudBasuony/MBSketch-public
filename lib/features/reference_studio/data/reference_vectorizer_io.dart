import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import '../../../core/rendering/local_trace_svg.dart';
import '../../../core/rendering/paint_writing.dart';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../application/ports/reference_vectorizer.dart';
import '../application/processing/reference_background.dart';
import '../application/processing/reference_color_trace.dart';
import 'native/reference_writing_native.dart';
import '../application/ports/reference_writing_recognizer.dart';

/// Bundled MIT-licensed native tracer. No Python, network or AI tokens required.
class LocalReferenceVectorizer implements CancellableReferenceVectorizer {
  /// An injected recognizer transfers its dedicated cancellation scope to this
  /// converter; it must not be shared with another active conversion owner.
  LocalReferenceVectorizer({
    this.supportDirectory,
    this.preserveBackground = false,
    ReferenceWritingRecognizer? writingRecognizer,
  }) : _writingRecognizer =
           writingRecognizer ?? NativeReferenceWritingRecognizer();
  final bool preserveBackground;
  final ReferenceWritingRecognizer _writingRecognizer;
  final Set<Process> _processes = {};
  int _epoch = 0;
  @override
  Future<void> cancel() async {
    _epoch++;
    for (final process in _processes) {
      process.kill();
    }
    await _writingRecognizer.cancel();
  }

  final Directory? supportDirectory;
  static const digest =
      'e0b739ff18634dc9abd27497a43bd3a589a887fc8be9a577811ffc8bd3a1dbd8';
  static const sandboxDigest =
      'f35dce1627150d454bdac2aedbab1ac9dbd4709182fb9a0cf8c91f67a7ef1ff5';
  @override
  Future<String> trace(Uint8List png) async {
    final epoch = _epoch;
    if (!Platform.isMacOS) {
      throw UnsupportedError('Local SVG conversion requires macOS');
    }
    final sandboxed = Platform.environment.containsKey(
      'APP_SANDBOX_CONTAINER_ID',
    );
    final expectedDigest = sandboxed ? sandboxDigest : digest;
    final asset = sandboxed ? 'vtracer-macos-sandbox' : 'vtracer-macos';
    final support = supportDirectory ?? await getApplicationSupportDirectory();
    final root = Directory('${support.path}/Reference Studio/tools');
    await root.create(recursive: true);
    final File executable;
    if (sandboxed) {
      // Sandboxed apps must execute their signed bundled helper directly.
      // Executables copied into the writable container are denied by macOS.
      final contents = File(Platform.resolvedExecutable).parent.parent;
      executable = File(
        '${contents.path}/Frameworks/App.framework/Resources/'
        'flutter_assets/assets/native_tools/vtracer/$asset',
      );
      if (!await executable.exists() ||
          sha256.convert(await executable.readAsBytes()).toString() !=
              expectedDigest) {
        throw StateError(
          'Missing or invalid bundled vectorizer; rebuild the app',
        );
      }
    } else {
      final bytes = (await rootBundle.load(
        'assets/native_tools/vtracer/$asset',
      )).buffer.asUint8List();
      if (sha256.convert(bytes).toString() != expectedDigest) {
        throw StateError('Invalid vectorizer');
      }
      executable = File('${root.path}/vtracer-$expectedDigest');
      if (!await executable.exists() ||
          sha256.convert(await executable.readAsBytes()).toString() !=
              expectedDigest) {
        await executable.writeAsBytes(bytes, flush: true);
        final mode = await Process.run('/bin/chmod', ['700', executable.path]);
        if (mode.exitCode != 0) throw StateError('Cannot prepare vectorizer');
      }
    }
    final temp = await root.createTemp('trace-');
    Process? process;
    try {
      final transparent = preserveBackground
          ? png
          : await transparentReferencePng(png);
      final svg = await detailedReferenceColors(
        transparent,
        exactColors: preserveBackground,
      );
      if (svg.length > 128000000) {
        throw StateError('SVG too large; select smaller elements');
      }
      final mask = File('${temp.path}/ink.png');
      await mask.writeAsBytes(await _inkMask(transparent));
      final pen = File('${temp.path}/ink.svg');
      if (epoch != _epoch) throw StateError('Conversion cancelled');
      process = await Process.start(executable.path, [
        '--input',
        mask.path,
        '--output',
        pen.path,
        '--colormode',
        'bw',
        '--mode',
        'spline',
        '--filter_speckle',
        '0',
        '--path_precision',
        '3',
        '--segment_length',
        '3.5',
      ]);
      _processes.add(process);
      if (epoch != _epoch) process.kill();
      final penOut = process.stdout.drain<void>(),
          penErr = process.stderr.drain<void>();
      final penCode = await process.exitCode.timeout(
        const Duration(minutes: 3),
      );
      await Future.wait([penOut, penErr]);
      if (penCode != 0 || !await pen.exists()) {
        throw StateError('Pen conversion failed');
      }
      final writing = await _writingRecognizer.recognize(transparent);
      if (epoch != _epoch) throw StateError('Conversion cancelled');
      return await compute(combineLocalTrace, {
        'color': svg,
        'reveal': contourPaintReveal,
        'pen': await pen.readAsString(),
        if (writing.isNotEmpty)
          'writing': jsonEncode(paintWritingJson(writing)),
      });
    } finally {
      if (process != null) _processes.remove(process);
      process?.kill();
      if (await temp.exists()) await temp.delete(recursive: true);
    }
  }
}

// Threshold the approved pixels, not thousands of overlapping colour islands.
// White/transparent paper never becomes a dense black pen texture.
Future<Uint8List> _inkMask(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  try {
    final raw = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    final pixels = await compute(_thresholdInk, raw);
    final ready = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      image.width,
      image.height,
      ui.PixelFormat.rgba8888,
      ready.complete,
    );
    final mask = await ready.future;
    try {
      return (await mask.toByteData(format: ui.ImageByteFormat.png))!.buffer
          .asUint8List();
    } finally {
      mask.dispose();
    }
  } finally {
    image.dispose();
  }
}

Uint8List _thresholdInk(Uint8List pixels) {
  for (var i = 0; i < pixels.length; i += 4) {
    // rawRgba is premultiplied: composite over white before thresholding.
    final paper = 255 - pixels[i + 3];
    final luminance =
        .2126 * pixels[i] +
        .7152 * pixels[i + 1] +
        .0722 * pixels[i + 2] +
        paper;
    final ink = luminance < 145 ? 0 : 255;
    pixels[i] = ink;
    pixels[i + 1] = ink;
    pixels[i + 2] = ink;
    pixels[i + 3] = 255;
  }
  return pixels;
}
