import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/rendering.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

class _Clock extends ValueNotifier<double> {
  _Clock() : super(0);
  bool get listening => hasListeners;
}

class _DelayedArtworkStore extends ArtworkStore {
  int active = 0, maximum = 0;
  final loaded = <Artwork>[];
  @override
  Future<Artwork> load(Graphic graphic) async {
    active++;
    if (active > maximum) maximum = active;
    try {
      await Future<void>.delayed(
        Duration(milliseconds: 8 - int.parse(graphic.text!) % 7),
      );
      final picture = ui.PictureRecorder();
      Canvas(picture);
      final artwork = Artwork(
        picture.endRecording(),
        const Size(20, 20),
        [],
        [],
      );
      loaded.add(artwork);
      return artwork;
    } finally {
      active--;
    }
  }

  @override
  Future<void> dispose() async {
    for (final artwork in loaded) {
      artwork.dispose();
    }
    await super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('bounded artwork batches preserve source order, visibility and timing despite out-of-order completion', () async {
    final store = _DelayedArtworkStore();
    try {
      final visible = [
        for (var i = 0; i < 13; i++)
          Graphic(text: '$i', duration: .4 + i / 10, delay: .1),
      ];
      final hidden = Graphic(text: 'not loaded', visible: false);
      final scene = Scene(
        graphics: [visible.first, hidden, ...visible.skip(1)],
        holdDuration: 2,
      );
      final plan = await ScenePlan.build(scene, const ProjectSettings(), store);
      expect(store.maximum, 4);
      expect(store.active, 0);
      expect(plan.graphics.map((g) => g.graphic.id), visible.map((g) => g.id));
      double cursor = 0;
      for (var i = 0; i < visible.length; i++) {
        expect(plan.graphics[i].start, closeTo(cursor + .1, 1e-10));
        expect(plan.graphics[i].duration, visible[i].duration);
        cursor += .1 + visible[i].duration;
      }
      expect(plan.duration, closeTo(cursor + 2, 1e-10));
    } finally {
      await store.dispose();
    }
  });

  test('closing during a large plan drains pending artwork once and prevents later batches', () async {
    final store = ArtworkStore();
    final plan = ScenePlan.build(
      Scene(
        graphics: [
          for (var i = 0; i < 12; i++)
            Graphic(
              svg:
                  '<svg width="20" height="20"><path d="M0 $i L20 20" stroke="red"/></svg>',
            ),
        ],
      ),
      const ProjectSettings(),
      store,
    );
    final failure = expectLater(plan, throwsStateError);
    final disposal = store.dispose();
    expect(identical(disposal, store.dispose()), true);
    await expectLater(store.load(Graphic(text: 'late load')), throwsStateError);
    await disposal;
    await failure;
    expect(store.hands, isEmpty);
    expect(store.customHands, isEmpty);
  });

  test('late and duplicate custom hand decoding cannot retain images after shutdown', () async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.purple, BlendMode.src);
    final picture = recorder.endRecording();
    final image = await picture.toImage(2, 2);
    late final String encoded;
    try {
      encoded = base64Encode(
        (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
            .asUint8List(),
      );
    } finally {
      image.dispose();
      picture.dispose();
    }
    final store = ArtworkStore();
    await Future.wait([
      store.loadCustomHand(encoded),
      store.loadCustomHand(encoded),
    ]);
    expect(store.customHands.length, 1);
    await store.dispose();
    expect(store.customHands, isEmpty);
    final closing = ArtworkStore();
    final pending = closing.loadCustomHand(encoded);
    await closing.dispose();
    await pending;
    expect(closing.customHands, isEmpty);
    expect(closing.customHandSizes, isEmpty);
  });

  test(
    'superseded plan finishes its pending batch but starts no further artwork',
    () async {
      final store = _DelayedArtworkStore();
      var current = true;
      try {
        final project = DoodleProject(
          scenes: [
            Scene(graphics: [for (var i = 0; i < 20; i++) Graphic(text: '$i')]),
            Scene(graphics: [Graphic(text: '21')]),
          ],
        );
        final pending = ProjectPlan.build(
          project,
          store,
          isCurrent: () => current,
        );
        final cancelled = expectLater(
          pending,
          throwsA(isA<PlanBuildCancelled>()),
        );
        await Future<void>.delayed(const Duration(milliseconds: 1));
        current = false;
        await cancelled;
        expect(store.loaded.length, 4);
        expect(store.active, 0);
        final replacement = await ScenePlan.build(
          Scene(graphics: [Graphic(text: '22')]),
          const ProjectSettings(),
          store,
        );
        expect(replacement.graphics.single.graphic.text, '22');
      } finally {
        await store.dispose();
      }
    },
  );

  testWidgets(
    'preview clock repaints shared renderer without rebuilding widgets and releases listeners',
    (tester) async {
      final store = ArtworkStore();
      final clock = _Clock();
      final key = GlobalKey();
      try {
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(hand: -1),
            scenes: [
              Scene(
                graphics: [
                  Graphic(
                    svg: '<svg width="100" height="60"><rect x="4" y="4" width="90" height="50" fill="white" stroke="purple" stroke-width="4"/><path d="M10 30L80 30L65 15M80 30L65 45" fill="none" stroke="green" stroke-width="3"/></svg>',
                    x: 20,
                    y: 20,
                    width: 120,
                    height: 80,
                    duration: 1,
                  ),
                ],
              ),
            ],
          ),
          store,
        );
        final renderer = DoodleRenderer(store);
        var builds = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (_) {
                builds++;
                return Center(
                  child: RepaintBoundary(
                    key: key,
                    child: CustomPaint(
                      size: const Size(240, 135),
                      painter: ScenePainter(
                        renderer: renderer,
                        plan: plan,
                        time: 0,
                        clock: clock,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        expect(clock.listening, true);
        final initialBuilds = builds;
        for (final time in [0.0, .25, .7, 1.5]) {
          clock.value = time;
          await tester.pump();
          await tester.runAsync(() async {
            final recorder = ui.PictureRecorder();
            ScenePainter(
              renderer: renderer,
              plan: plan,
              time: time,
            ).paint(Canvas(recorder), const Size(240, 135));
            final picture = recorder.endRecording();
            final expected = await picture.toImage(240, 135);
            final boundary =
                key.currentContext!.findRenderObject() as RenderRepaintBoundary;
            final actual = await boundary.toImage(pixelRatio: 1);
            try {
              expect(
                (await actual.toByteData())!.buffer.asUint8List(),
                (await expected.toByteData())!.buffer.asUint8List(),
              );
            } finally {
              actual.dispose();
              expected.dispose();
              picture.dispose();
            }
          });
          expect(builds, initialBuilds);
          final paint =
              tester
                      .widget<CustomPaint>(
                        find.byWidgetPredicate(
                          (w) => w is CustomPaint && w.painter is ScenePainter,
                        ),
                      )
                      .painter!
                  as ScenePainter;
          expect(paint.time, time);
        }
        await tester.pumpWidget(const SizedBox());
        expect(clock.listening, false);
      } finally {
        await tester.pumpWidget(const SizedBox());
        clock.dispose();
        await store.dispose();
      }
    },
  );
}
