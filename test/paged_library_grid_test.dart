import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/paged_library_grid.dart';

void main() {
  testWidgets('builds lazily, expands batches and resets after search', (
    tester,
  ) async {
    var built = 0;
    Widget page(String query, int count) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 300,
          height: 350,
          child: PagedLibraryGrid(
            key: ValueKey(query),
            itemCount: count,
            itemBuilder: (_, i) {
              built++;
              return Text('Graphic $i');
            },
          ),
        ),
      ),
    );
    await tester.pumpWidget(page('', 45));
    expect(built, lessThan(20));
    int count() =>
        ((tester.widget<GridView>(find.byType(GridView))).childrenDelegate
                as SliverChildBuilderDelegate)
            .childCount!;
    expect(count(), 20);
    await tester.tap(find.text('Load more graphics'));
    await tester.pump();
    expect(count(), 40);
    await tester.tap(find.text('Load more graphics'));
    await tester.pump();
    expect(count(), 45);
    expect(find.text('Load more graphics'), findsNothing);
    await tester.pumpWidget(page('new search', 30));
    expect(count(), 20);
    await tester.pumpWidget(page('new search', 3));
    expect(count(), 3);
    expect(find.text('Load more graphics'), findsNothing);
  });

  testWidgets(
    'requests the next storage page when loaded items are exhausted',
    (tester) async {
      var loaded = 20;
      var requests = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 350,
              child: StatefulBuilder(
                builder: (context, setState) => PagedLibraryGrid(
                  itemCount: loaded,
                  hasMore: loaded < 40,
                  onLoadMore: () async {
                    requests++;
                    setState(() => loaded = 40);
                  },
                  itemBuilder: (_, index) => Text('Stored $index'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Load more graphics'));
      await tester.pump();
      expect(requests, 1);
      final grid = tester.widget<GridView>(find.byType(GridView));
      expect(
        (grid.childrenDelegate as SliverChildBuilderDelegate).childCount,
        40,
      );
    },
  );
}
