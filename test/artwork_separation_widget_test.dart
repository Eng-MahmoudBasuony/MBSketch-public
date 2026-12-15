import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/reference_studio/presentation/artwork_separation/artwork_separation_cubit.dart';
import 'package:mbsketch/features/reference_studio/presentation/artwork_separation/artwork_separation_dialog.dart';
import 'package:mbsketch/features/reference_studio/domain/animation/artwork_separation_policy.dart';

import 'reference_studio_test.dart' show FakeImages, FakeVectorizer;
import 'script_studio_test.dart' show FakeStudioAi;

class ControlledSeparation extends ArtworkSeparationCubit {
  ControlledSeparation(ArtworkStore art)
    : super(
        original: Graphic(id: 'source'),
        images: FakeImages(Uint8List(0)),
        planner: FakeStudioAi(),
        model: 'test',
        vectorizer: FakeVectorizer(),
        artworks: art,
      );
  int starts = 0, cancellations = 0;
  @override
  Future<void> prepare() async {
    starts++;
    emit(const ArtworkSeparationState(busy: true));
  }

  void ready() => emit(
    ArtworkSeparationState(
      parts: [
        for (final id in ['device', 'arrow'])
          ArtworkSeparationPart(
            Graphic(id: id, name: id),
            const Rect.fromLTWH(0, 0, 1, 1),
          ),
      ],
    ),
  );
  @override
  Future<void> cancel() async {
    cancellations++;
  }
}

void main() {
  for (final locale in ['en', 'ar']) {
    for (final valid in [true, false]) {
      testWidgets(
        'separation review and stale gating remain accessible in $locale valid=$valid',
        (tester) async {
          tester.view.physicalSize = const Size(640, 500);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final art = ArtworkStore(),
              cubit = ControlledSeparation(ArtworkStore());
          addTearDown(() async {
            await cubit.close();
            await cubit.artworks.dispose();
            await art.dispose();
          });
          bool? applied;
          int reviews = 0;
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(locale),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: ThemeData(
                brightness: locale == 'ar' ? Brightness.dark : Brightness.light,
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () async {
                      applied = await showDialog<bool>(
                        context: context,
                        builder: (_) => ArtworkSeparationDialog(
                          cubit: cubit,
                          onReview: () async {
                            reviews++;
                            return valid;
                          },
                        ),
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          final apply = find.byType(FilledButton);
          expect(tester.widget<FilledButton>(apply).onPressed, isNull);
          await tester.tap(find.byType(OutlinedButton));
          await tester.pump();
          expect(cubit.starts, 1);
          expect(find.byType(LinearProgressIndicator), findsOneWidget);
          expect(
            tester
                .widget<OutlinedButton>(find.byType(OutlinedButton))
                .onPressed,
            isNull,
          );
          cubit.ready();
          await tester.pumpAndSettle();
          expect(tester.widget<FilledButton>(apply).onPressed, isNull);
          final review = find.text(
            locale == 'ar'
                ? 'مراجعة توقيت العناصر المستقلة'
                : 'Review independent element timing',
          );
          await tester.ensureVisible(review);
          await tester.tap(review);
          await tester.pumpAndSettle();
          expect(reviews, 1);
          expect(
            tester.widget<FilledButton>(apply).onPressed,
            valid ? isNotNull : isNull,
          );
          if (valid) {
            await tester.tap(apply);
            await tester.pumpAndSettle();
            expect(applied, true);
          } else {
            await tester.tap(find.text(locale == 'ar' ? 'إلغاء' : 'Cancel'));
            await tester.pumpAndSettle();
            expect(applied, false);
            expect(cubit.cancellations, 1);
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
