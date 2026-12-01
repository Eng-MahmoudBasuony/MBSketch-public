import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mbsketch/features/reference_studio/presentation/cutout_editor/reference_cutout_dialog.dart';

import 'reference_cutout_test.dart' as h;

void main() {
  for (final lang in ['en', 'ar']) {
    testWidgets('cutout review, drawing, preview and cancel work in $lang', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1100, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final bytes = (await tester.runAsync(h.fixture))!;
      List<List<Offset>>? result;
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showDialog<List<List<Offset>>>(
                  context: context,
                  builder: (_) => ReferenceCutoutDialog(
                    source: bytes,
                    initial: const [],
                    name: 'Bubble',
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final canvas = find.byKey(const ValueKey('cutout-canvas'));
      final bounds = tester.getRect(canvas);
      for (final p in [
        const Offset(.1, .1),
        const Offset(.9, .1),
        const Offset(.9, .4),
        const Offset(.1, .4),
      ]) {
        await tester.tapAt(
          bounds.topLeft + Offset(p.dx * bounds.width, p.dy * bounds.height),
        );
        await tester.pump();
      }
      await tester.tap(
        find.text(lang == 'ar' ? 'إغلاق المسار' : 'Close outline'),
      );
      await tester.pump();
      await tester.dragFrom(
        bounds.topLeft + Offset(bounds.width * .1, bounds.height * .1),
        const Offset(25, 0),
      );
      await tester.pump();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.byType(ClipPath), findsWidgets);
      await tester.tap(
        find.text(lang == 'ar' ? 'تطبيق العزل' : 'Apply isolation'),
      );
      await tester.pumpAndSettle();
      expect(result!.single.length, 4);
      expect(result!.single.first.dx, greaterThan(.1));
      expect(tester.takeException(), isNull);
      result = null;
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(lang == 'ar' ? 'إلغاء' : 'Cancel'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });
  }
}
