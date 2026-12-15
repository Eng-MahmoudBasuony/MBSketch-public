import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/timeline_band.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/timeline_scene_card.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/timeline_strip.dart';
import 'package:mbsketch/l10n/app_strings.dart';

void main() {
  testWidgets(
    'narrow camera bands retain the tooltip and hit target at large text sizes',
    (tester) async {
      var taps = 0;
      const description = 'حركة الكاميرا';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Center(
                  child: SizedBox(
                    width: 12,
                    height: 20,
                    child: TimelineBand(
                      description,
                      Icons.videocam_outlined,
                      () => taps++,
                      compact: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip(description));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'overview keeps current actions, locale and geometry on selection changes',
    (tester) async {
      final art = ArtworkStore();
      addTearDown(art.dispose);
      final renderer = DoodleRenderer(art);
      final project = DoodleProject(
        scenes: List.generate(3, (i) => Scene(id: 's$i', name: 'Scene $i')),
      );
      final calls = <int>[];
      Future<void> show(
        int selection, {
        bool arabic = false,
        double zoom = 1,
        bool enabled = true,
        DoodleProject? replacement,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(arabic ? 'ar' : 'en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: arabic ? ThemeData.dark() : ThemeData.light(),
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(
                  textScaler: TextScaler.linear(arabic ? 1.4 : 1),
                ),
                child: SizedBox(
                  width: 360,
                  height: 180,
                  child: TimelineStrip(
                    project: replacement ?? project,
                    plan: null,
                    renderer: renderer,
                    zoom: zoom,
                    selected: selection,
                    onPreview: enabled
                        ? (index) => calls.add(selection * 10 + index)
                        : null,
                    onSelect: (_) {},
                    onMenu: (_, _) {},
                    onCamera: (_, _) {},
                    onAudio: (_) {},
                    onMusic: () {},
                    onAdd: () {},
                    onReorder: (_, _) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      TimelineSceneCard first() => tester.widget<TimelineSceneCard>(
        find.byType(TimelineSceneCard).first,
      );
      await show(1);
      final cached = first();
      expect(find.textContaining('s '), findsWidgets);
      await show(2);
      expect(first(), same(cached));
      final preview = find.byKey(const ValueKey('scene-preview-s0'));
      await tester.tap(preview);
      expect(calls, [20]);
      await show(2, arabic: true);
      expect(find.textContaining('ث '), findsWidgets);
      await show(2, zoom: 0.5, enabled: false);
      expect(first().item.width, lessThan(cached.item.width));
      expect(first().onPreview, isNull);
      await show(
        0,
        replacement: project.copyWith(scenes: [Scene(id: 'new')]),
      );
      expect(first().drag.id, 'new');
      expect(first().selected, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
