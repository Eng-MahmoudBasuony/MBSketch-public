import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/snapshot/application/scene_snapshot.dart';
import 'package:mbsketch/features/snapshot/application/snapshot_brand.dart';
import 'package:mbsketch/features/snapshot/application/snapshot_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Outfit',
    )..addFont(rootBundle.load('assets/fonts/Outfit.ttf'))).load();
  });
  late ArtworkStore store;
  late DoodleRenderer renderer;
  late ProjectPlan plan;
  setUp(() async {
    store = ArtworkStore();
    renderer = DoodleRenderer(store);
    plan = await ProjectPlan.build(
      DoodleProject(
        settings: const ProjectSettings(
          videoWidth: 320,
          videoHeight: 180,
          strokeWidth: 1,
        ),
        scenes: [
          Scene(
            graphics: [
              Graphic(
                svg: '<svg width="100" height="20"><path d="M0 10L100 10" stroke="red" fill="none"/></svg>',
                width: 100,
                height: 20,
                x: 20,
                y: 20,
                duration: 2,
              ),
            ],
          ),
          Scene(
            graphics: [
              Graphic(
                svg: '<svg width="100" height="50"><rect width="100" height="50" fill="blue"/></svg>',
                width: 100,
                height: 50,
                x: 20,
                y: 20,
              ),
            ],
          ),
        ],
      ),
      store,
    );
  });
  tearDown(() async => store.dispose());

  Future<Image> decode(List<int> bytes) async {
    final buffer = await ImmutableBuffer.fromUint8List(
      Uint8List.fromList(bytes),
    );
    final descriptor = await ImageDescriptor.encoded(buffer);
    final codec = await descriptor.instantiateCodec();
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
      descriptor.dispose();
      buffer.dispose();
    }
  }

  test(
    'snapshot lockup stays inside every corner in landscape and portrait',
    () {
      for (final size in [
        const Size(3840, 2160),
        const Size(2160, 3840),
        const Size(1000, 1000),
      ]) {
        for (final corner in [
          'topLeft',
          'topRight',
          'bottomLeft',
          'bottomRight',
        ]) {
          final rect = SnapshotBrand.bounds(size, corner);
          expect((Offset.zero & size).contains(rect.topLeft), isTrue);
          expect((Offset.zero & size).contains(rect.bottomRight), isTrue);
        }
      }
    },
  );

  test('snapshot retains personal owner identity without changing artwork, project or video', () async {
    final branded = await ProjectPlan.build(
      plan.project.copyWith(
        settings: plan.project.settings.copyWith(showBrand: true),
      ),
      store,
    );
    final before = branded.project.encode();
    final videoBefore = await renderer.frame(branded, .5, hideHand: true);
    for (final editing in [false, true]) {
      final sceneId = editing ? branded.project.scenes.last.id : null;
      final bytes = await SceneSnapshot(
        plan: branded,
        time: .5,
        sceneId: sceneId,
      ).png(renderer);
      final image = await decode(bytes);
      final plain = await decode(
        await SceneSnapshot(
          plan: plan,
          time: .5,
          sceneId: sceneId,
        ).png(renderer),
      );
      final pixels = (await image.toByteData())!.buffer.asUint8List();
      final baseline = (await plain.toByteData())!.buffer.asUint8List();
      final rect = SnapshotBrand.bounds(
        Size(image.width.toDouble(), image.height.toDouble()),
        'bottomRight',
      ).inflate(5);
      final colors = <int>{};
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          final i = (y * image.width + x) * 4;
          if (rect.contains(Offset(x.toDouble(), y.toDouble()))) {
            if (pixels[i + 3] == 255) {
              colors.add(
                (pixels[i] << 16) | (pixels[i + 1] << 8) | pixels[i + 2],
              );
            }
          } else if (pixels[i] != baseline[i] ||
              pixels[i + 1] != baseline[i + 1] ||
              pixels[i + 2] != baseline[i + 2] ||
              pixels[i + 3] != baseline[i + 3]) {
            fail('Artwork outside branding changed at $x,$y');
          }
        }
      }
      for (final color in [0x0c1230, 0x1575de, 0x1c9ea6, 0xcc7b3f, 0xf0eddc]) {
        expect(colors, contains(color), reason: 'Original personal mark color');
      }
      if (Platform.environment['SNAPSHOT_EVIDENCE'] != null && editing) {
        File('/tmp/mbsketch-snapshot-brand.png').writeAsBytesSync(bytes);
      }
      image.dispose();
      plain.dispose();
    }
    final videoAfter = await renderer.frame(branded, .5, hideHand: true);
    expect(
      (await videoAfter.toByteData())!.buffer.asUint8List(),
      orderedEquals((await videoBefore.toByteData())!.buffer.asUint8List()),
    );
    expect(branded.project.encode(), before);
    videoBefore.dispose();
    videoAfter.dispose();
  });

  test('4K PNG captures selected full scene, excluding other scenes and editor overlays', () async {
    final request = SceneSnapshot(
      plan: plan,
      time: 0,
      sceneId: plan.project.scenes.last.id,
    );
    final before = plan.project.encode();
    final image = await decode(await request.png(renderer));
    try {
      expect(image.width, 3840);
      expect(image.height, 2160);
      final pixels = (await image.toByteData())!.buffer.asUint8List();
      final scale = image.width / plan.project.settings.size.width;
      final pixel =
          ((40 * scale).round() * image.width + (40 * scale).round()) * 4;
      expect(pixels.sublist(pixel, pixel + 4), [0, 0, 255, 255]);
      expect(plan.project.encode(), before);
    } finally {
      image.dispose();
    }
  });

  test('paused capture matches full-quality export at the selected time without a hand', () async {
    const time = .5;
    final request = SceneSnapshot(plan: plan, time: time);
    final image = await decode(await request.png(renderer));
    final frame = await renderer.frame(
      plan,
      time,
      scale: request.outputSize.width / plan.project.settings.size.width,
      hideHand: true,
    );
    try {
      expect(
        (await image.toByteData())!.buffer.asUint8List(),
        orderedEquals((await frame.toByteData())!.buffer.asUint8List()),
      );
    } finally {
      image.dispose();
      frame.dispose();
    }
  });

  test('transparent PNG retains alpha and output respects portrait/native resolution', () async {
    final transparent = await ProjectPlan.build(
      plan.project.copyWith(
        settings: plan.project.settings.copyWith(
          boardBackground: BoardBackground.transparent,
        ),
      ),
      store,
    );
    final image = await decode(
      await SceneSnapshot(
        plan: transparent,
        time: 0,
        sceneId: transparent.project.scenes.last.id,
      ).png(renderer),
    );
    try {
      final pixels = (await image.toByteData())!.buffer.asUint8List();
      expect(pixels[3], 0);
    } finally {
      image.dispose();
    }
    final portrait = ProjectPlan(
      plan.project.copyWith(
        settings: plan.project.settings.copyWith(
          videoWidth: 1080,
          videoHeight: 1920,
        ),
      ),
      plan.segments,
      plan.duration,
    );
    expect(
      SceneSnapshot(plan: portrait, time: 0).outputSize,
      const Size(2160, 3840),
    );
    final native = ProjectPlan(
      plan.project.copyWith(
        settings: plan.project.settings.copyWith(
          videoWidth: 7680,
          videoHeight: 4320,
        ),
      ),
      plan.segments,
      plan.duration,
    );
    expect(
      SceneSnapshot(plan: native, time: 0).outputSize,
      const Size(7680, 4320),
    );
  });

  test(
    'save cancellation, errors and repeated clicks leave the project unchanged',
    () async {
      final before = plan.project.encode();
      var calls = 0;
      final cubit = SnapshotCubit(
        renderer: renderer,
        save: (name, bytes) async {
          calls++;
          expect(name.endsWith('.png'), isTrue);
          expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
          return calls == 1 ? null : Uri.file("/saved.png");
        },
      );
      final request = SceneSnapshot(plan: plan, time: 0);
      final saving = cubit.capture(request);
      expect(cubit.state, isTrue);
      expect(await cubit.capture(request), SnapshotResult.busy);
      expect(await saving, SnapshotResult.cancelled);
      expect(cubit.state, isFalse);
      expect(calls, 1);
      expect(await cubit.capture(request), SnapshotResult.saved);
      expect(cubit.state, isFalse);
      await cubit.close();
      final failing = SnapshotCubit(
        renderer: renderer,
        save: (_, _) async => throw StateError('disk'),
      );
      await expectLater(failing.capture(request), throwsStateError);
      expect(failing.state, isFalse);
      expect(plan.project.encode(), before);
      await failing.close();
    },
  );
}
