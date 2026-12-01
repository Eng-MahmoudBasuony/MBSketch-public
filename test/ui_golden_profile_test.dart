import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/ui_golden_profile.dart';

const _renderer = {
  'frameworkVersion': '3.47.9',
  'frameworkRevision': 'fixture-framework',
  'engineRevision': 'fixture-engine',
  'engineContentHash': 'fixture-engine-content',
  'dartSdkVersion': '3.13.7',
};

Map<String, String> _environment(String version) => {
  ..._renderer,
  'operatingSystem': 'macos',
  'osVersion': version,
  'architecture': 'arm64',
};

final class _FontBundle extends CachingAssetBundle {
  _FontBundle(this.bytes);
  final Uint8List bytes;

  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(bytes);
}

Future<Uint8List> _pixels(ui.Color color, {bool changeOnePixel = false}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)..drawColor(color, ui.BlendMode.src);
  if (changeOnePixel) {
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, 1, 1),
      ui.Paint()..color = const ui.Color(0xffff0000),
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(100, 100);
  try {
    final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    return Uint8List.sublistView(data);
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List original, variant, onePixelChanged;
  final font = Uint8List.fromList([1, 2, 3]);
  late Directory temporary, goldens;

  setUpAll(() async {
    original = await _pixels(const ui.Color(0xffff0000));
    variant = await _pixels(const ui.Color(0xff0000ff));
    onePixelChanged = await _pixels(
      const ui.Color(0xff0000ff),
      changeOnePixel: true,
    );
  });
  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('mbsketch-ui-golden-');
    goldens = await Directory('${temporary.path}/goldens').create();
    await File('${goldens.path}/sample.png').writeAsBytes(original);
    final hosted = await Directory('${goldens.path}/macos15').create();
    await File('${hosted.path}/sample.png').writeAsBytes(variant);
  });
  tearDown(() => temporary.delete(recursive: true));

  Map<String, dynamic> manifest() {
    Map<String, String> reference(String path, Uint8List bytes) => {
      'path': path,
      'sha256': sha256.convert(bytes).toString(),
    };
    final masters = {'sample.png': reference('sample.png', original)};
    return {
      'schemaVersion': 1,
      'renderer': _renderer,
      'fontAssets': {'fonts/fixture.ttf': sha256.convert(font).toString()},
      'masters': masters,
      'profiles': <Map<String, dynamic>>[
        {
          'id': 'macos15',
          'environment': {
            'operatingSystem': 'macos',
            'osVersion': '15.8.2',
            'architecture': 'arm64',
          },
          'references': {
            'sample.png': reference('macos15/sample.png', variant),
          },
        },
        {
          'id': 'macos27',
          'environment': {
            'operatingSystem': 'macos',
            'osVersion': '27.2.1',
            'architecture': 'arm64',
          },
          'references': masters,
        },
      ],
    };
  }

  test(
    'one observed profile selects one explicit reference and keeps URI scope',
    () {
      final hosted = UiGoldenProfile.select(manifest(), _environment('15.8.2'));
      final local = UiGoldenProfile.select(manifest(), _environment('27.2.1'));
      expect(
        hosted.referencePath('goldens/sample.png'),
        'goldens/macos15/sample.png',
      );
      expect(
        hosted.referencePath('../goldens/sample.png'),
        '../goldens/macos15/sample.png',
      );
      expect(local.referencePath('goldens/sample.png'), 'goldens/sample.png');
    },
  );

  test('unknown OS, SDK or running ABI fails without a reference fallback', () {
    for (final change in [
      {'osVersion': '27.2.2'},
      {'operatingSystem': 'linux'},
      {'frameworkRevision': 'another-framework'},
      {'engineRevision': 'another-engine'},
      {'architecture': 'macos_x64'},
    ]) {
      expect(
        () => UiGoldenProfile.select(manifest(), {
          ..._environment('15.8.2'),
          ...change,
        }),
        throwsStateError,
      );
    }
  });

  test('running Dart target distinguishes arm64 from Rosetta x64', () {
    expect(
      uiGoldenRuntimeArchitecture('3.13.7 (stable) on "macos_arm64"'),
      'arm64',
    );
    expect(
      uiGoldenRuntimeArchitecture('3.13.7 (stable) on "macos_x64"'),
      'x64',
    );
    expect(
      () => uiGoldenRuntimeArchitecture('3.13.7 on "linux_arm64"'),
      throwsStateError,
    );
  });

  test('declared references reject URI payloads and redirected masters', () {
    for (final path in [
      'macos15/%2e%2e/sample.png',
      'macos15/?q/sample.png',
      'macos15/#fragment/sample.png',
      r'macos15\sample.png',
      '//host/sample.png',
      '/sample.png',
      '../sample.png',
    ]) {
      final value = manifest();
      ((value['profiles'] as List).first['references']
              as Map)['sample.png']['path'] =
          path;
      expect(
        () => UiGoldenProfile.select(value, _environment('15.8.2')),
        throwsFormatException,
        reason: path,
      );
    }
    final value = manifest();
    (value['masters'] as Map)['sample.png']['path'] = 'macos15/sample.png';
    expect(
      () => UiGoldenProfile.select(value, _environment('15.8.2')),
      throwsFormatException,
    );
  });

  test('unreviewed paths and missing profile entries fail clearly', () {
    final value = manifest();
    final profile = UiGoldenProfile.select(value, _environment('15.8.2'));
    for (final path in [
      'goldens/other.png',
      '../../goldens/sample.png',
      '/sample.png',
    ]) {
      expect(() => profile.referencePath(path), throwsArgumentError);
    }
    (value['profiles'] as List).first['references'] = <String, dynamic>{};
    expect(
      () => UiGoldenProfile.select(value, _environment('15.8.2')),
      throwsFormatException,
    );
  });

  test('ambiguous environments cannot choose an arbitrary profile', () {
    final value = manifest();
    final profiles = value['profiles'] as List;
    profiles.add({
      ...profiles.first as Map<String, dynamic>,
      'id': 'duplicate-environment',
    });
    expect(
      () => UiGoldenProfile.select(value, _environment('15.8.2')),
      throwsFormatException,
    );
  });

  test(
    'missing or altered references cannot silently replace reviewed bytes',
    () async {
      final profile = UiGoldenProfile.select(
        manifest(),
        _environment('27.2.1'),
      );
      await profile.verifyReferenceFiles(goldens);
      final file = File('${goldens.path}/macos15/sample.png');
      await file.writeAsBytes(original);
      await expectLater(
        profile.verifyReferenceFiles(goldens),
        throwsStateError,
      );
      await file.delete();
      await expectLater(
        profile.verifyReferenceFiles(goldens),
        throwsStateError,
      );
    },
  );

  test('font byte drift fails before visual comparison', () async {
    final profile = UiGoldenProfile.select(manifest(), _environment('27.2.1'));
    await profile.verifyFontAssets(_FontBundle(font));
    await expectLater(
      profile.verifyFontAssets(_FontBundle(Uint8List.fromList([1, 2, 4]))),
      throwsStateError,
    );
  });

  test(
    'strict selected reference rejects one pixel and the other profile image',
    () async {
      final profile = UiGoldenProfile.select(
        manifest(),
        _environment('15.8.2'),
      );
      final comparator = LocalFileComparator(
        temporary.uri.resolve('fixture_test.dart'),
      );
      final reference = Uri.parse(profile.referencePath('goldens/sample.png'));
      expect(await comparator.compare(variant, reference), isTrue);
      await expectLater(
        comparator.compare(onePixelChanged, reference),
        throwsA(isA<FlutterError>()),
      );
      // The original master matches these bytes; it must not be tried on mismatch.
      await expectLater(
        comparator.compare(original, reference),
        throwsA(isA<FlutterError>()),
      );
    },
  );
}
