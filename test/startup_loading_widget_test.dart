import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/startup/data/startup_artwork_assets.dart';
import 'package:mbsketch/features/startup/presentation/startup/widgets/startup_illustration.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final artwork = StartupArtworkAssets();
  setUpAll(artwork.load);
  tearDownAll(artwork.dispose);
  testWidgets(
    'loading keeps moving; a delayed frame does not jump; readiness finishes',
    (tester) async {
      final progress = <double>[], speeds = <double>[];
      var completed = 0;
      Widget view({bool ready = false, bool reduced = false}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: StartupIllustration(
            artwork: artwork,
            preparationReady: ready,
            onProgress: progress.add,
            onMotion: speeds.add,
            onComplete: () => completed++,
          ),
        ),
      );
      await tester.pumpWidget(view());
      await tester.pump();
      for (var i = 0; i < 180; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(completed, 0);
      expect(progress.last, greaterThan(progress[progress.length - 20]));
      final before = progress.last;
      await tester.pump(const Duration(seconds: 2));
      expect(progress.last - before, lessThan(.025));
      expect(speeds.last, 0);
      await tester.pumpWidget(view(ready: true));
      for (var i = 0; i < 300 && completed == 0; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(completed, 1);
      expect(progress.last, 1);
      expect(speeds.last, 0);
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('reduce motion ends waiting and cancels its ticker', (
    tester,
  ) async {
    var completed = 0;
    Widget view(bool reduced) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: StartupIllustration(
          artwork: artwork,
          preparationReady: false,
          onComplete: () => completed++,
        ),
      ),
    );
    await tester.pumpWidget(view(false));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(view(true));
    await tester.pump();
    expect(completed, 1);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(const SizedBox());
  });
}
