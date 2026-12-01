import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/layer_header.dart';

class _ArtworkStore extends ArtworkStore {
  _ArtworkStore() : artwork = _artwork();
  final Artwork artwork;
  static Artwork _artwork() {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder);
    return Artwork(
      recorder.endRecording(),
      const ui.Size(20, 20),
      const [],
      const [],
    );
  }

  @override
  Future<Artwork> load(Graphic graphic) async => artwork;
  @override
  Future<void> dispose() async {
    artwork.dispose();
    await super.dispose();
  }
}

Widget host(
  Widget child, {
  required TargetPlatform platform,
  bool accessible = false,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: ThemeData(platform: platform, visualDensity: VisualDensity.compact),
  home: MediaQuery(
    data: MediaQueryData(accessibleNavigation: accessible),
    child: Scaffold(
      body: Directionality(
        textDirection: direction,
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  ),
);

void main() {
  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.macOS,
  ]) {
    for (final accessible in [false, true]) {
      testWidgets(
        'layer action preserves visual size and adaptive hit area on $platform accessible=$accessible',
        (tester) async {
          final semantics = tester.ensureSemantics();
          try {
            var presses = 0;
            await tester.pumpWidget(
              host(
                LayerAction(
                  icon: Icons.lock_outline,
                  label: 'Lock layer',
                  active: false,
                  onPressed: () => presses++,
                  size: 28,
                ),
                platform: platform,
                accessible: accessible,
              ),
            );
            final large = platform != TargetPlatform.macOS || accessible;
            final button = find.byType(IconButton);
            expect(tester.getSize(button), Size.square(large ? 48 : 28));
            expect(
              tester.widget<Icon>(find.byIcon(Icons.lock_outline)).size,
              19,
            );
            final decorations = find.descendant(
              of: find.byType(LayerAction),
              matching: find.byType(DecoratedBox),
            );
            expect(tester.getSize(decorations.first), const Size(28, 28));
            final rect = tester.getRect(button);
            await tester.tapAt(Offset(rect.left + 2, rect.center.dy));
            await tester.pump();
            expect(presses, 1);
            expect(tester.getSemantics(button).label, contains('Lock layer'));
            final node = tester.getSemantics(button);
            expect(node.flagsCollection.isButton, isTrue);
            expect(node.flagsCollection.isToggled, ui.Tristate.isFalse);
            expect(
              node.getSemanticsData().hasAction(ui.SemanticsAction.tap),
              isTrue,
            );
            tester.semantics.tap(find.semantics.byLabel('Lock layer'));
            await tester.pump();
            expect(presses, 2);
            await tester.pumpWidget(
              host(
                LayerAction(
                  icon: Icons.lock_outline,
                  label: 'Lock layer',
                  active: true,
                  onPressed: () => presses++,
                  size: 28,
                ),
                platform: platform,
                accessible: accessible,
              ),
            );
            await tester.pump();
            expect(tester.getSemantics(button).label, contains('Lock layer'));
            expect(
              tester.getSemantics(button).flagsCollection.isToggled,
              ui.Tristate.isTrue,
            );

            expect(tester.takeException(), isNull);
          } finally {
            semantics.dispose();
          }
        },
      );
    }
  }
  testWidgets(
    'layer platform scope is local and never overrides accessibility targets',
    (tester) async {
      final inheritedPlatforms = <TargetPlatform>[];
      Widget scoped(TargetPlatform platform, {bool accessible = false}) =>
          LayerInteractionTheme(
            platform: platform,
            child: host(
              Builder(
                builder: (context) {
                  inheritedPlatforms.add(Theme.of(context).platform);
                  return LayerAction(
                    icon: Icons.lock_outline,
                    label: 'Lock layer',
                    active: false,
                    onPressed: () {},
                    size: 28,
                  );
                },
              ),
              platform: TargetPlatform.android,
              accessible: accessible,
            ),
          );
      await tester.pumpWidget(scoped(TargetPlatform.macOS));
      expect(tester.getSize(find.byType(IconButton)), const Size(28, 28));
      expect(inheritedPlatforms.last, TargetPlatform.android);
      await tester.pumpWidget(scoped(TargetPlatform.iOS));
      expect(tester.getSize(find.byType(IconButton)), const Size(48, 48));
      expect(inheritedPlatforms.last, TargetPlatform.android);
      await tester.pumpWidget(scoped(TargetPlatform.macOS, accessible: true));
      expect(tester.getSize(find.byType(IconButton)), const Size(48, 48));
      expect(
        inheritedPlatforms.every((value) => value == TargetPlatform.android),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );
  for (final direction in TextDirection.values) {
    for (final width in [280.0, 200.0, 144.0, 110.0]) {
      testWidgets(
        'compact touch layer fits width $width in $direction without shrinking targets',
        (tester) async {
          final store = _ArtworkStore();
          var locks = 0, visibility = 0;
          await tester.pumpWidget(
            host(
              SizedBox(
                width: width,
                height: 48,
                child: LayerHeader(
                  graphic: Graphic(name: 'Owned layer'),
                  artworks: store,
                  index: 0,
                  onLock: () => locks++,
                  onVisibility: () => visibility++,
                  compact: true,
                ),
              ),
              platform: TargetPlatform.android,
              direction: direction,
            ),
          );
          await tester.pump();
          for (final action in tester.widgetList<LayerAction>(
            find.byType(LayerAction),
          )) {
            expect(tester.getSize(find.byWidget(action)), const Size(48, 48));
          }
          expect(
            tester.getSize(find.byType(ReorderableDragStartListener)),
            const Size(48, 48),
          );
          final lock = find.byTooltip('Lock layer');
          if (width < 144) {
            final scroll = find.byType(SingleChildScrollView);
            await tester.drag(scroll, const Offset(-50, 0));
            await tester.pumpAndSettle();
          }
          await tester.ensureVisible(lock);
          await tester.pumpAndSettle();
          await tester.tap(lock);
          await tester.pump();
          expect(locks, 1);
          final visible = find.byTooltip('Hide layer');
          await tester.ensureVisible(visible);
          await tester.pumpAndSettle();
          await tester.tap(visible);
          await tester.pump();
          expect(visibility, 1);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await store.dispose();
        },
      );
    }
  }
  testWidgets('desktop compact layer keeps dense target dimensions', (
    tester,
  ) async {
    final store = _ArtworkStore();
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 280,
          height: 48,
          child: LayerHeader(
            graphic: Graphic(name: 'Owned layer'),
            artworks: store,
            index: 0,
            onLock: () {},
            onVisibility: () {},
            compact: true,
          ),
        ),
        platform: TargetPlatform.macOS,
      ),
    );
    await tester.pump();
    for (final action in tester.widgetList<LayerAction>(
      find.byType(LayerAction),
    )) {
      expect(tester.getSize(find.byWidget(action)), const Size(28, 28));
    }
    expect(
      tester.getSize(find.byType(ReorderableDragStartListener)),
      const Size(24, 36),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await store.dispose();
  });
}
