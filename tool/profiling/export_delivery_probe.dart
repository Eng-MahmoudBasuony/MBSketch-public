// Native Release QA only. DELIVERY benchmark, not a rendering benchmark.
// Launch the same compiled executable in a fresh process for each mode:
// MBSKETCH_EXPORT_PROBE_MODE=bytes|file|picker|cancel
// Optional picker initial folder: MBSKETCH_EXPORT_PROBE_DESTINATION=/absolute/qa/folder
// Never reads/writes user preferences or opens user projects.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/platform/export/desktop_export_file_delivery.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:mbsketch/core/media/export/export_artifact.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

const _fixtureBytes = 256 * 1024 * 1024;
final _status = ValueNotifier<String>(
  'Preparing isolated export delivery check…',
);

Future<String> _digest(File file) async =>
    (await sha256.bind(file.openRead()).single).toString();

class _Rss {
  _Rss() : baseline = ProcessInfo.currentRss, peak = ProcessInfo.currentRss {
    timer = Timer.periodic(const Duration(milliseconds: 10), (_) => sample());
  }
  final int baseline;
  int peak;
  late final Timer timer;
  void sample() {
    final current = ProcessInfo.currentRss;
    if (current > peak) peak = current;
  }

  Map<String, Object> stop() {
    sample();
    timer.cancel();
    return {
      'baselineRssBytes': baseline,
      'peakRssBytes': peak,
      'peakDeltaRssBytes': peak - baseline,
      'endingRssBytes': ProcessInfo.currentRss,
      'samplingIntervalMs': 10,
    };
  }
}

Future<Map<String, Object?>> _delivery(String mode, Directory owned) async {
  final source = File('${owned.path}/source.bin');
  final destination = File('${owned.path}/delivered.bin');
  final opened = await source.open(mode: FileMode.write);
  try {
    // Identical deterministic sparse fixtures in fresh processes. These sparse
    // bytes are still read/copied in full; no all-file input buffer is created.
    await opened.truncate(_fixtureBytes);
    await opened.setPosition(0);
    await opened.writeFrom(utf8.encode('MBSketch export delivery fixture'));
    await opened.setPosition(_fixtureBytes - 4);
    await opened.writeFrom([1, 2, 3, 4]);
  } finally {
    await opened.close();
  }
  _status.value = 'DELIVERY ONLY: $mode · 256 MiB';
  await Future<void>.delayed(const Duration(seconds: 1));
  final rss = _Rss();
  final clock = Stopwatch()..start();
  Uint8List? held;
  Object? cleanupIssue;
  try {
    if (mode == 'bytes') {
      held = await source.readAsBytes();
      rss.sample(); // Required: capture the materialized buffer before any GC.
      await destination.writeAsBytes(held);
      rss.sample();
    } else {
      cleanupIssue = await copyExportFile(
        source: source,
        destination: destination,
      );
      rss.sample();
    }
    clock.stop();
    final measured = rss.stop();
    final sourceHash = await _digest(source);
    final destinationHash = await _digest(destination);
    final result = <String, Object?>{
      'scope': 'DELIVERY ONLY; excludes rendering and encoding',
      'mode': mode,
      'fixtureBytes': _fixtureBytes,
      'bytesHeldAfterDelivery': held?.length ?? 0,
      'elapsedMicroseconds': clock.elapsedMicroseconds,
      ...measured,
      'sourceSha256': sourceHash,
      'deliveredSha256': destinationHash,
      'hashesMatch': sourceHash == destinationHash,
      'deliveredBytes': await destination.length(),
      'cleanupWarning': cleanupIssue?.toString(),
      'measurementNote': 'Fresh native process; RSS includes Flutter/native heap and OS accounting. This is not a frame-time or rendering-quality measurement.',
    };
    held = null;
    if (sourceHash != destinationHash) {
      throw StateError('Delivery hash mismatch.');
    }
    return result;
  } finally {
    rss.timer.cancel();
  }
}

Future<Map<String, Object?>> _picker() async {
  final store = ArtworkStore();
  try {
    final project = DoodleProject(
      title: 'Isolated native export delivery check',
      settings: const ProjectSettings(
        videoWidth: 1920,
        videoHeight: 1080,
        hand: 4,
        showBrand: true,
      ),
      scenes: [
        Scene(
          holdDuration: .1,
          graphics: [
            Graphic(
              svg: '<svg width="960" height="540"><path d="M120 300 Q480 80 840 300" fill="none" stroke="#2878cc" stroke-width="12"/></svg>',
              width: 960,
              height: 540,
              duration: .3,
            ),
          ],
        ),
      ],
    );
    _status.value = 'Encoding a real 1080p MOV with the production renderer and bundled encoder…';
    final plan = await ProjectPlan.build(project, store);
    final artifact = await ExportService().artifact(
      plan,
      DoodleRenderer(store),
      (_) {},
      format: 'mov',
    );
    try {
      final source = File(artifact.filePath!);
      final sourceHash = await _digest(source);
      final bytes = await source.length();
      final name = 'mbsketch-export-artifact-check-$pid.mov';
      stdout.writeln(
        'EXPORT_DELIVERY_PROBE_SOURCE=${jsonEncode({'fileName': name, 'sourceSha256': sourceHash, 'sourceBytes': bytes})}',
      );
      await stdout.flush();
      _status.value =
          'Native Save dialog: save $name into the separate QA folder.';
      final saved = await saveDesktopExportFile(
        sourcePath: source.path,
        fileName: name,
        mimeType: 'video/quicktime',
        initialDirectory:
            Platform.environment['MBSKETCH_EXPORT_PROBE_DESTINATION'],
      );
      if (saved.location == null) {
        return {
          'scope': 'REAL NATIVE PICKER + PRODUCTION 1080p MOV',
          'cancelled': true,
          'sourceBytes': bytes,
        };
      }
      // The native callback follows a committed save, then releases its
      // selected-file security-scope lease. Do not reopen that external path
      // from this sandbox. The host independently verifies its bytes/hash.
      return {
        'scope': 'REAL NATIVE PICKER + PRODUCTION 1080p MOV',
        'cancelled': false,
        'width': 1920,
        'height': 1080,
        'sourceBytes': bytes,
        'sourceSha256': sourceHash,
        'nativeSaveCompleted': true,
        'requiresHostVerification': true,
        'savedFile': saved.location!.toFilePath(),
        'cleanupWarning': saved.cleanupError?.toString(),
        'savedOutputPreservedForReview': true,
        'ownershipNote': 'The user-selected output is preserved. Only encoder artifacts and this probe temporary fixture directory are disposed.',
      };
    } finally {
      await artifact.dispose();
    }
  } finally {
    await store.dispose();
  }
}

class _ProbePaths extends PathProviderPlatform {
  _ProbePaths(this.path, this.delegate);
  final String path;
  final PathProviderPlatform delegate;
  @override
  Future<String?> getTemporaryPath() async => path;
  @override
  Future<String?> getApplicationSupportPath() =>
      delegate.getApplicationSupportPath();
  @override
  Future<String?> getLibraryPath() => delegate.getLibraryPath();
  @override
  Future<String?> getApplicationDocumentsPath() =>
      delegate.getApplicationDocumentsPath();
  @override
  Future<String?> getApplicationCachePath() =>
      delegate.getApplicationCachePath();
  @override
  Future<String?> getExternalStoragePath() => delegate.getExternalStoragePath();
  @override
  Future<List<String>?> getExternalCachePaths() =>
      delegate.getExternalCachePaths();
  @override
  Future<List<String>?> getExternalStoragePaths({StorageDirectory? type}) =>
      delegate.getExternalStoragePaths(type: type);
  @override
  Future<String?> getDownloadsPath() => delegate.getDownloadsPath();
}

Future<Map<String, Object?>> _cancellation(Directory owned) async {
  final store = ArtworkStore();
  final previous = PathProviderPlatform.instance;
  final cases = <Map<String, Object?>>[];
  try {
    final plan = await ProjectPlan.build(
      DoodleProject(
        settings: const ProjectSettings(
          videoWidth: 1920,
          videoHeight: 1080,
          hand: 4,
        ),
        scenes: [
          Scene(
            graphics: [
              Graphic(
                svg: '<svg width="960" height="540"><path d="M120 300 Q480 80 840 300" fill="none" stroke="#2878cc" stroke-width="12"/></svg>',
                width: 960,
                height: 540,
                duration: 2,
              ),
            ],
          ),
        ],
      ),
      store,
    );
    for (final delay in <int?>[0, 1, 5, 20, 50, null]) {
      final caseRoot = await owned.createTemp('cancel-');
      PathProviderPlatform.instance = _ProbePaths(caseRoot.path, previous);
      final service = ExportService();
      final trigger = delay == null ? 'first-progress' : 'timer-${delay}ms';
      _status.value = 'Actual bundled 1080p encoder cancellation: $trigger';
      final timer = delay == null
          ? null
          : Timer(
              Duration(milliseconds: delay),
              () => service.cancelled = true,
            );
      final elapsed = Stopwatch()..start();
      ExportArtifact? artifact;
      Object? failure;
      var cancelled = false, progressCalls = 0;
      try {
        artifact = await service.artifact(plan, DoodleRenderer(store), (_) {
          progressCalls++;
          if (delay == null) service.cancelled = true;
        }, format: 'mov');
      } on ExportCancelled {
        cancelled = true;
      } catch (error) {
        failure = error;
      } finally {
        timer?.cancel();
        await artifact?.dispose();
        elapsed.stop();
      }
      final parent = Directory('${caseRoot.path}/mbsketch-exports');
      final remaining = await parent.exists()
          ? await parent.list().map((entry) => entry.path).toList()
          : <String>[];
      final passed =
          cancelled &&
          remaining.isEmpty &&
          failure == null &&
          (delay != null || progressCalls > 0);
      cases.add({
        'trigger': trigger,
        'cancelled': cancelled,
        'cancelRequested': service.cancelled,
        'progressCalls': progressCalls,
        'elapsedMicroseconds': elapsed.elapsedMicroseconds,
        'remainingOwnedStages': remaining,
        'error': failure?.toString(),
        'passed': passed,
      });
      if (!passed) {
        throw StateError(
          'Native cancellation case failed: ${jsonEncode(cases.last)}',
        );
      }
    }
    return {
      'scope': 'ACTUAL BUNDLED ENCODER CANCELLATION; no timeout is swallowed',
      'width': 1920,
      'height': 1080,
      'cancellationsPassed': true,
      'cases': cases,
      'qualificationNote': 'Timer cases sample early startup; first-progress proves an active frame writer. Real FIFO unit fixtures separately prove waiting/delayed reader EOF handshakes.',
    };
  } finally {
    PathProviderPlatform.instance = previous;
    await store.dispose();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: ValueListenableBuilder<String>(
              valueListenable: _status,
              builder: (_, value, _) => Text(
                value,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await Future<void>.delayed(const Duration(seconds: 1));
  final mode = Platform.environment['MBSKETCH_EXPORT_PROBE_MODE'] ?? 'file';
  final owned = await Directory.systemTemp.createTemp(
    'mbsketch-export-delivery-probe-',
  );
  final result = <String, Object?>{
    'mode': mode,
    'pid': pid,
    'releaseMode': const bool.fromEnvironment('dart.vm.product'),
  };
  var exitCode = 0;
  try {
    if (!['bytes', 'file', 'picker', 'cancel'].contains(mode)) {
      throw ArgumentError.value(mode, 'MBSKETCH_EXPORT_PROBE_MODE');
    }
    result.addAll(
      mode == 'picker'
          ? await _picker()
          : mode == 'cancel'
          ? await _cancellation(owned)
          : await _delivery(mode, owned),
    );
    result['passed'] =
        result['hashesMatch'] == true || result['cancellationsPassed'] == true;
    if (result['requiresHostVerification'] == true) {
      result['passed'] = null;
      result['status'] = 'awaitingHostVerification';
      result['qualification'] = 'Native save completed. The host must independently hash the destination against sourceSha256 before this gate is qualified.';
    }
    if (result['cancelled'] == true) {
      result['qualification'] = 'Cancelled; no native save gate established.';
      exitCode = 2;
    }
  } catch (error, stack) {
    exitCode = 1;
    result.addAll({'passed': false, 'error': '$error', 'stack': '$stack'});
  } finally {
    try {
      await owned.delete(recursive: true);
      result['ownedFixtureCleanup'] = true;
    } catch (error) {
      result['ownedFixtureCleanup'] = false;
      result['fixtureCleanupError'] = '$error';
      exitCode = 1;
    }
  }
  result['rssAfterCleanupBytes'] = ProcessInfo.currentRss;
  final output = File(
    '${Directory.systemTemp.path}/mbsketch-export-delivery-$mode-$pid.json',
  );
  await output.writeAsString(
    const JsonEncoder.withIndent('  ').convert(result),
    flush: true,
  );
  stdout.writeln('EXPORT_DELIVERY_PROBE_RESULT=${output.path}');
  stdout.writeln(jsonEncode(result));
  await stdout.flush();
  _status.value = result['requiresHostVerification'] == true
      ? 'Native save completed. Awaiting host hash verification.'
      : exitCode == 0
      ? 'Export delivery check completed.'
      : 'Export delivery check failed. See JSON diagnostics.';
  await Future<void>.delayed(const Duration(seconds: 1));
  exit(exitCode);
}
