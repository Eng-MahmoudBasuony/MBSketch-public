import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/widgets/editor_playback_controls.dart';
import 'package:mbsketch/features/segment_preview/domain/preview_range.dart';
import 'package:mbsketch/features/timeline_view/domain/sessions/playback_scope_cubit.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_panel.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/timeline_range_controls.dart';
import 'package:mbsketch/l10n/app_strings.dart';

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    for (final size in [(360.0, 1.3), (320.0, 2.0), (402.0, 1.0)]) {
      testWidgets(
        'timeline keeps tracks and controls reachable $locale $size',
        (tester) async {
          final clock = ValueNotifier<double>(0);
          addTearDown(clock.dispose);
          final strings = lookupAppLocalizations(locale);
          var played = false;
          const tracks = ValueKey('tracks');
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: locale.languageCode == 'ar'
                  ? ThemeData.dark()
                  : ThemeData.light(),
              home: Scaffold(
                body: MediaQuery(
                  data: MediaQueryData(
                    size: Size(size.$1, 640),
                    textScaler: TextScaler.linear(size.$2),
                  ),
                  child: SizedBox(
                    width: size.$1,
                    height: 308,
                    child: TimelinePanel(
                      projectId: 'demo',
                      sceneId: 'scene',
                      plan: null,
                      currentTime: () => clock.value,
                      onAdd: () {},
                      playbackControls: EditorPlaybackControls(
                        clock: clock,
                        duration: 1,
                        mode: PlaybackScope.project,
                        playing: false,
                        onToggle: () => played = true,
                        onStop: () {},
                      ),
                      rangeControls: TimelineRangeControls(
                        scope: PlaybackScopeState(
                          name: strings.untitledProject,
                          range: const PreviewRange(0, 1),
                        ),
                        onLoopChanged: (_) {},
                        onAdjustRange: () {},
                      ),
                      tracks: (_) =>
                          const ColoredBox(key: tracks, color: Colors.blue),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(find.byKey(tracks)).height,
            greaterThanOrEqualTo(80),
          );
          await tester.tap(find.byKey(const ValueKey('timeline-play')));
          expect(played, isTrue);
          clock.value = 1;
          await tester.pump();
          expect(find.text('00:01.00 / 00:01.00'), findsOneWidget);
          final zoom = find.byTooltip(strings.timelineZoom);
          await tester.ensureVisible(zoom);
          await tester.pumpAndSettle();
          expect(zoom.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
