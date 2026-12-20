import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/custom_hand_placement.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/hand_rig.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/hand_settings/data/custom_hand_calibration.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/project_settings_cubit.dart';

Future<Uint8List> sample() =>
    File('assets/hands/ink-pen-wheat-right-v1.png').readAsBytes();

Future<Uint8List> fixture(void Function(ui.Canvas) draw) async {
  final recorder = ui.PictureRecorder();
  draw(ui.Canvas(recorder));
  final pic = recorder.endRecording();
  final image = await pic.toImage(900, 620);
  final result = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  pic.dispose();
  return result!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'hand outside the library imports as a draft and survives reopen and undo',
    () async {
      final store = ArtworkStore();
      final editor = EditorCubit(
        store,
        project: DoodleProject(
          settings: const ProjectSettings(hand: 5),
          scenes: [Scene()],
        ),
      );
      final draft = ProjectSettingsCubit(editor);
      addTearDown(store.dispose);
      addTearDown(editor.close);
      addTearDown(draft.close);
      await draft.importCustomHand(sample);
      expect(editor.state.project.settings.customHand, isNull);
      final placement = draft.state.settings.customHandPlacement;
      expect(placement.tipX * 1536, closeTo(276, 4));
      expect(placement.tipY * 1024, closeTo(637, 4));
      expect(placement.fit, isNull);
      expect(placement.landmarks, isNotNull);
      expect(draft.apply(), isTrue);
      final saved = DoodleProject.decode(editor.state.project.encode())
          .settings;
      expect(saved.customHandPlacement, placement);
      final size = placement.landmarks!.size;
      final rig = HandRig.imported(saved.customHandPlacement, size)!;
      expect(rig, same(HandRig.imported(saved.customHandPlacement, size)));
      expect(HandRig.imported(placement, const ui.Size(100, 100)), isNull);
      const target = ui.Offset(50, 70);
      final rect = placement.placement(target, size, .55);
      expect((rect.topLeft + rig.tip * .55 - target).distance, lessThan(.0001));
      final moved = rig.positions((
        index: .1,
        thumb: -.07,
        middle: .03,
        wrist: .08,
      ));
      final base = rig.coordinates;
      var moving = 0;
      for (int i = 0; i < base.length; i += 2) {
        final point = ui.Offset(base[i], base[i + 1]);
        final delta = (ui.Offset(moved[i], moved[i + 1]) - point).distance;
        if ((point - rig.tip).distance < 40) expect(delta, 0);
        if (delta > 2) moving++;
      }
      expect(moving, greaterThan(100));
      editor.undo();
      expect(
        editor.state.project.settings.customHandPlacement,
        CustomHandPlacement.legacy,
      );
      editor.redo();
      expect(editor.state.project.settings.customHandPlacement, placement);
    },
  );
  test('reflected, padded and scaled upload retains its own nib', () async {
    final codec = await ui.instantiateImageCodec(await sample());
    final image = (await codec.getNextFrame()).image;
    final bytes = await fixture((canvas) {
      canvas.translate(830, 54);
      canvas.scale(-.5, .5);
      canvas.drawImage(image, ui.Offset.zero, ui.Paint());
    });
    image.dispose();
    codec.dispose();
    final match = await CustomHandCalibration.detect(bytes);
    final original = await CustomHandCalibration.detect(await sample());
    expect(match.fit, isNull);
    expect(
      match.landmarks!.wrist.dx,
      closeTo(830 - original.landmarks!.wrist.dx / 2, 24),
    );
    expect(match.tipX * 900, closeTo(830 - 138, 4));
    expect(match.tipY * 620, closeTo(54 + 319, 4));
  });
  test('invalid metadata cannot replace a valid manual placement', () {
    final manual = CustomHandPlacement(tipX: .23, tipY: .91, scale: .7);
    expect(
      CustomHandPlacement.fromJson({
        ...manual.toJson(),
        'fitV1': {'asset': 'x'},
      }),
      manual,
    );
  });
  test('invalid, opaque and unrelated silhouettes leave manual calibration available', () async {
    for (final bytes in [
      Uint8List(4),
      await fixture(
        (c) => c.drawColor(const ui.Color(0xffffffff), ui.BlendMode.src),
      ),
      await fixture(
        (c) => c.drawCircle(const ui.Offset(450, 310), 210, ui.Paint()),
      ),
    ]) {
      expect(
        await CustomHandCalibration.detect(bytes),
        CustomHandPlacement.legacy,
      );
    }
  });
}
