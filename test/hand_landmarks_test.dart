import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/custom_hand_placement.dart';
import 'package:mbsketch/core/rendering/hand_rig.dart';
import 'package:mbsketch/core/document/domain/grip_landmarks.dart';
import 'package:mbsketch/features/hand_settings/data/custom_hand_calibration.dart';
import 'package:mbsketch/features/hand_settings/data/finger_observations.dart';

import 'support/hand_mesh.dart';
import 'support/marker_observations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('mbsketch/hand-landmarks');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final sample = File('assets/hands/ink-pen-wheat-right-v1.png');
  const points = {
    'wrist': [1041, 713],
    'index': [572, 379],
    'indexBase': [796, 356],
    'thumb': [571, 573],
    'thumbBase': [748, 622],
    'middle': [485, 685],
    'middleBase': [590, 487],
  };
  test('occlusion recovery requires measured anchors on both sides', () {
    final partial =
        {
            ...points,
            'thumbTip': [412, 544],
            'middleDip': [521, 578],
          }
          ..remove('thumb')
          ..remove('index')
          ..remove('middle');
    final result = FingerObservations(partial).complete();
    expect(result['thumb'], [580, 583]);
    expect(result['middle'], [521, 578]);
    expect(result['index'], isNull);
    expect(
      FingerObservations({
        ...partial,
        'indexDip': [476, 458],
      }).complete()['index'],
      [636, 407],
    );
  });
  for (final marker in markerObservations.entries) {
    test(
      '${marker.key} keeps its mesh ordered during opposite turns',
      () async {
        messenger.setMockMethodCallHandler(channel, (_) async => marker.value);
        final data = await File('assets/hands/${marker.key}.png').readAsBytes();
        final placement = await CustomHandCalibration.detect(data);
        expect(placement.landmarks?.indexDip, isNotNull);
        final rig = HandRig.imported(placement, placement.sourceSize!)!;
        expect(minimumGripArea(rig), greaterThan(0));
      },
    );
  }
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('local landmarks drive the imported rig without an asset fit', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'detect');
      return {
        ...points,
        'indexDip': [475, 458],
      };
    });
    final placement = await CustomHandCalibration.detect(
      await sample.readAsBytes(),
    );
    expect(placement.landmarks?.vision, isTrue);
    expect(placement.landmarks?.wrist, const Offset(1041, 713));
    expect(placement.landmarks!.middle.pad.dx, greaterThan(500));
    expect(placement.landmarks!.index.pad.dy, lessThan(379));
    expect(placement.toJson(), isNot(contains('fitV1')));
    expect(CustomHandPlacement.fromJson(placement.toJson()), placement);
    final rig = HandRig.imported(placement, const Size(1536, 1024))!;
    expect((rig.tip - const Offset(276, 637)).distance, lessThan(2));
    final contact = placement.landmarks!.indexDip!;
    expect(contact.dx, lessThan(placement.landmarks!.index.pad.dx));
    expect(rig.profile.distal?.pad, contact);
    final old = placement.landmarks!.toJson()..remove('indexDip');
    final previous = CustomHandPlacement.fromJson({
      ...placement.toJson(),
      'landmarksV1': old,
    });
    expect(
      HandRig.imported(previous, previous.sourceSize!)!.profile.distal,
      isNull,
    );
    final smallest = minimumGripArea(rig);
    expect(smallest, greaterThan(0));
  });

  test(
    'a wrist on transparent padding falls back to silhouette geometry',
    () async {
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => {
          ...points,
          'wrist': [1, 1],
        },
      );
      final placement = await CustomHandCalibration.detect(
        await sample.readAsBytes(),
      );
      expect(placement.landmarks?.vision, isFalse);
      expect(placement.fit, isNull);
    },
  );

  test('old projects retain the original fit without a detection pass', () {
    final placement = CustomHandPlacement(
      tipX: .2,
      tipY: .6,
      scale: .65,
      fit: (
        asset: 'marker-dark-right-v1',
        size: const Size(1536, 1024),
        origin: Offset.zero,
        extent: const Offset(1536, 1024),
        cap: const Offset(923, 97),
      ),
    );
    final saved = CustomHandPlacement.fromJson(placement.toJson());
    expect(saved, placement);
    expect(saved.landmarks, isNull);
    expect(HandRig.imported(saved, saved.sourceSize!), isNotNull);
  });
}
