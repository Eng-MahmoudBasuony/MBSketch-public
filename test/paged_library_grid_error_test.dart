import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/paged_library_grid.dart';

Widget host(Widget child, [String language = 'en']) => MaterialApp(
  locale: Locale(language),
  supportedLocales: const [Locale('en'), Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: Scaffold(body: child),
);

void main() {
  for (final language in ['en', 'ar']) {
    testWidgets(
      'library page error retains rows, rejects duplicate requests and retries in $language',
      (tester) async {
        final requests = <Completer<void>>[];
        String tr(String key) =>
            language == 'ar' ? arabicStrings[key] ?? key : key;
        await tester.pumpWidget(
          host(
            PagedLibraryGrid(
              itemCount: 20,
              hasMore: true,
              itemBuilder: (_, index) => Text('graphic-$index'),
              onLoadMore: () {
                final request = Completer<void>();
                requests.add(request);
                return request.future;
              },
            ),
            language,
          ),
        );
        final button = find.widgetWithText(
          TextButton,
          tr('Load more graphics'),
        );
        final originalAction = tester.widget<TextButton>(button).onPressed!;
        // Both intents arrive before Flutter can rebuild the disabled button.
        originalAction();
        originalAction();
        await tester.pump();
        expect(requests, hasLength(1));
        expect(tester.widget<TextButton>(button).onPressed, isNull);
        expect(find.text('graphic-0'), findsOneWidget);
        requests.single.completeError(StateError('disk read failed'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.text(tr('Could not load more graphics. Try again.')),
          findsOneWidget,
        );
        expect(find.text('graphic-0'), findsOneWidget);
        final batch = tester
            .element(find.byType(GridView))
            .read<LibraryBatchCubit>();
        expect(batch.state.visible, 20);
        await tester.tap(button);
        await tester.pump();
        expect(requests, hasLength(2));
        expect(tester.widget<TextButton>(button).onPressed, isNull);
        requests.last.complete();
        await tester.pumpAndSettle();
        expect(batch.state.visible, 40);
        expect(
          find.text(tr('Could not load more graphics. Try again.')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'local library batches reveal existing items without remote reads',
    (tester) async {
      var remoteReads = 0;
      await tester.pumpWidget(
        host(
          PagedLibraryGrid(
            itemCount: 45,
            itemBuilder: (_, index) => Text('graphic-$index'),
            onLoadMore: () async {
              remoteReads++;
            },
          ),
        ),
      );
      final button = find.widgetWithText(TextButton, 'Load more graphics');
      final batch = tester
          .element(find.byType(GridView))
          .read<LibraryBatchCubit>();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(batch.state.visible, 40);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(batch.state.visible, 60);
      expect(remoteReads, 0);
      expect(button, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('closing a paging grid rejects late failure without emitting', (
    tester,
  ) async {
    final request = Completer<void>();
    await tester.pumpWidget(
      host(
        PagedLibraryGrid(
          itemCount: 0,
          hasMore: true,
          itemBuilder: (_, index) => Text('$index'),
          onLoadMore: () => request.future,
        ),
      ),
    );
    final batch = tester
        .element(find.byType(GridView))
        .read<LibraryBatchCubit>();
    await tester.tap(find.widgetWithText(TextButton, 'Load more graphics'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    expect(batch.isClosed, isTrue);
    request.completeError(StateError('late disk failure'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
