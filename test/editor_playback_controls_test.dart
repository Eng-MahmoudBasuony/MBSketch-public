import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/widgets/editor_playback_controls.dart';
import 'package:mbsketch/features/timeline_view/domain/sessions/playback_scope_cubit.dart';
import 'package:mbsketch/l10n/app_strings.dart';

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      'compact playback keeps the button stable during ticks $locale',
      (tester) async {
        final clock = ValueNotifier<double>(0);
        addTearDown(clock.dispose);
        var toggles = 0;
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SizedBox(
                width: 320,
                child: EditorPlaybackControls(
                  clock: clock,
                  duration: 12,
                  mode: PlaybackScope.selection,
                  playing: false,
                  onToggle: () => toggles++,
                  onStop: null,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final play = find.byKey(const ValueKey('timeline-play'));
        final button = tester.widget(play);
        expect(
          find.text(lookupAppLocalizations(locale).previewSelection),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.stop), findsNothing);
        clock.value = 1.25;
        await tester.pump();
        expect(find.text('00:01.25 / 00:12.00'), findsOneWidget);
        expect(tester.widget(play), same(button));
        await tester.tap(play);
        expect(toggles, 1);
      },
    );
  }
}
