import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/startup/data/startup_artwork_assets.dart';
import 'package:mbsketch/features/project_files/presentation/recent_projects/recent_projects_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/home/presentation/home/project_preview_service.dart';
import 'package:mbsketch/features/home/presentation/home/home_page.dart';
import 'package:mbsketch/features/home/presentation/home/widgets/home_brand.dart';
import 'package:mbsketch/features/home/presentation/home/widgets/recent_projects.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final direction in TextDirection.values) {
    testWidgets('video entry is optional and obeys busy state in $direction', (
      tester,
    ) async {
      var opened = 0;
      Widget view({bool enabled = true, bool visible = true}) => MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: direction,
            child: ProjectStartActions(
              onNew: () {},
              onOpen: () {},
              onVideo: visible ? () => opened++ : null,
              videoEnabled: enabled,
            ),
          ),
        ),
      );
      await tester.pumpWidget(view());
      await tester.tap(find.text('Video annotation'));
      expect(opened, 1);
      await tester.pumpWidget(view(enabled: false));
      await tester.tap(find.text('Video annotation'));
      expect(opened, 1);
      await tester.pumpWidget(view(visible: false));
      expect(find.text('Video annotation'), findsNothing);
      expect(find.text('New Project'), findsOneWidget);
      expect(find.text('Open Project'), findsOneWidget);
    });
  }
  DoodleProject fixture(String title) => DoodleProject(
    title: title,
    scenes: [
      Scene(
        graphics: [
          Graphic(
            svg: '<svg width="200" height="100"><rect x="10" y="10" width="180" height="80" fill="white" stroke="black"/><path d="M40 50L160 50" stroke="#baa7fd" stroke-width="8"/></svg>',
            width: 800,
            height: 400,
            x: 100,
            y: 80,
          ),
        ],
      ),
    ],
  );

  test('preview resolves latest source, caches by revision, retains aspect and closes safely', () async {
    final original = fixture('Saved');
    var stamp = 'one', reads = 0;
    final service = ProjectPreviewService(
      revision: (_) async => stamp,
      resolve: (p) async {
        reads++;
        return p;
      },
    );
    final before = original.encode();
    final first = await service.load(original);
    expect(first, isNotNull);
    expect(await service.load(original), same(first));
    expect(reads, 1);
    stamp = 'two';
    await service.load(original);
    expect(reads, 2);
    expect(original.encode(), before);
    final codec = await ui.instantiateImageCodec(first!);
    final image = (await codec.getNextFrame()).image;
    expect(
      image.width / image.height,
      closeTo(original.settings.size.aspectRatio, .01),
    );
    image.dispose();
    codec.dispose();
    await service.close();
    expect(await service.load(original), isNull);
  });

  test(
    'preview defers uncached rendering and close releases a blocked idle gate',
    () async {
      final idle = Completer<void>();
      var reads = 0, waits = 0;
      final service = ProjectPreviewService(
        waitForIdle: () {
          waits++;
          return idle.future;
        },
        resolve: (project) async {
          reads++;
          return project;
        },
      );
      final pending = service.load(fixture('Deferred'));
      await Future<void>.delayed(Duration.zero);
      expect(waits, 1);
      expect(reads, 0);
      await service.close();
      expect(await pending, isNull);
      expect(reads, 0);
      // The borrowed scheduler task can complete later without starting work.
      idle.complete();
    },
  );

  test('valid preview cache bypasses idle waits and revision changes still invalidate', () async {
    var stamp = 'one', waits = 0;
    final service = ProjectPreviewService(
      revision: (_) async => stamp,
      waitForIdle: () async {
        waits++;
      },
    );
    final project = fixture('Cached');
    final first = await service.load(project);
    final coldWaits = waits;
    expect(coldWaits, greaterThanOrEqualTo(3));
    service.noteScroll();
    expect(await service.load(project), same(first));
    expect(waits, coldWaits);
    stamp = 'two';
    expect(await service.load(project), orderedEquals(first!));
    expect(waits, greaterThan(coldWaits));
    await service.close();
  });

  test('preview skips empty and hidden leading scenes without changing the document', () async {
    final content = fixture('Content');
    final source = content.copyWith(
      scenes: [
        Scene(),
        Scene(
          graphics: [
            content.scenes.first.graphics.first.copyWith(visible: false),
          ],
        ),
        content.scenes.first,
      ],
    );
    final service = ProjectPreviewService();
    final before = source.encode();
    expect(
      await service.load(source),
      orderedEquals((await service.load(content))!),
    );
    expect(source.encode(), before);
    await service.close();
  });

  test(
    'failed previews do not poison the queue and close cancels pending work',
    () async {
      var reads = 0;
      final entered = Completer<void>();
      final release = Completer<void>();
      final service = ProjectPreviewService(
        resolve: (project) async {
          reads++;
          if (reads == 1) throw StateError('missing file');
          entered.complete();
          await release.future;
          return project;
        },
      );
      final project = fixture('Recoverable');
      await expectLater(service.load(project), throwsStateError);
      final active = service.load(project);
      await entered.future;
      final queued = service.load(project);
      final closing = service.close();
      release.complete();
      expect(await active, isNull);
      expect(await queued, isNull);
      await closing;
      expect(reads, 2);
    },
  );

  test(
    'direct scroll pulses share one cancellable quiet gate without a ticker',
    () {
      fakeAsync((clock) {
        var reads = 0;
        final release = Completer<DoodleProject>();
        final service = ProjectPreviewService(
          waitForIdle: () async {},
          resolve: (_) {
            reads++;
            return release.future;
          },
        );
        final result = service.load(fixture('Wheel'));
        service.noteScroll();
        clock.flushMicrotasks();
        expect(reads, 0);
        expect(clock.nonPeriodicTimerCount, 1);
        for (var i = 0; i < 8; i++) {
          service.noteScroll();
        }
        expect(clock.nonPeriodicTimerCount, 1);
        clock.elapse(ProjectPreviewService.scrollQuietPeriod);
        expect(reads, 0);
        clock.elapse(ProjectPreviewService.scrollQuietPeriod);
        expect(reads, 1);
        final closing = service.close();
        release.complete(fixture('Wheel'));
        var closed = false, resolved = false;
        closing.then((_) => closed = true);
        result.then((bytes) {
          expect(bytes, isNull);
          resolved = true;
        });
        clock.flushMicrotasks();
        expect(closed && resolved, isTrue);
        expect(clock.nonPeriodicTimerCount, 0);
      });
    },
  );

  test('closing a scrolling preview cancels its timer and never resolves the project', () {
    fakeAsync((clock) {
      var reads = 0, finished = false;
      final service = ProjectPreviewService(
        resolve: (p) async {
          reads++;
          return p;
        },
      );
      service.noteScroll();
      service.load(fixture('Cancelled')).then((bytes) {
        expect(bytes, isNull);
        finished = true;
      });
      clock.flushMicrotasks();
      service.close();
      clock.flushMicrotasks();
      expect(reads, 0);
      expect(finished, isTrue);
      expect(clock.nonPeriodicTimerCount, 0);
    });
  });

  testWidgets('home artwork providers are decoded before the ready handoff', (
    tester,
  ) async {
    PaintingBinding.instance.imageCache.clear();
    late BuildContext pageContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            pageContext = context;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.runAsync(() => precacheHomeArtwork(pageContext));
    await tester.pump();
    for (final asset in [
      HomeLayout.boardAsset,
      StartupArtworkAssets.paperAsset,
      StartupArtworkAssets.logoAsset,
      StartupArtworkAssets.strokeAsset,
      StartupArtworkAssets.pencilAsset,
    ]) {
      final key = await AssetImage(asset)
          .obtainKey(createLocalImageConfiguration(pageContext));
      final status = PaintingBinding.instance.imageCache.statusForKey(key);
      expect(status.pending, isFalse);
      expect(status.keepAlive, isTrue, reason: asset);
    }
    await tester.pumpWidget(const SizedBox());
    PaintingBinding.instance.imageCache.clear();
  });

  for (final language in ['ar', 'en']) {
    for (final appearance in [
      (Brightness.dark, AppearancePalette.reference),
      (Brightness.light, AppearancePalette.reference),
      (Brightness.dark, AppearancePalette.classic),
      (Brightness.light, AppearancePalette.classic),
    ]) {
      for (final width in [360.0, 800.0, 1440.0]) {
        testWidgets(
          'home $language $width $appearance retains actions, search and layout',
          (tester) async {
            tester.view.physicalSize = Size(width, 1100);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final projects = [fixture('Alpha'), fixture('Beta')];
            final cubit = RecentProjectsCubit(
              read: () async => projects,
              write: (_, {bool reorder = false}) async {},
              path: (_) async => null,
            );
            await cubit.load();
            addTearDown(cubit.close);
            var news = 0, opens = 0, restores = 0;
            await tester.pumpWidget(
              MaterialApp(
                locale: Locale(language),
                supportedLocales: const [Locale('ar'), Locale('en')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                theme: MBSketchThemes.build(
                  appearance.$1,
                  language,
                  appearance.$2,
                ),
                home: Scaffold(
                  body: HomePage(
                    recentProjects: cubit,
                    onNew: () => news++,
                    onOpen: () => opens++,
                    recovery: projects.first,
                    onRecover: () => restores++,
                    onOpenRecent: (_) async {},
                    onReveal: (_) async {},
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final brand = find.byType(HomeBrand);
            final backing = tester.widget<DecoratedBox>(
              find
                  .descendant(of: brand, matching: find.byType(DecoratedBox))
                  .first,
            );
            expect(
              (backing.decoration as BoxDecoration).color,
              appearance.$1 == Brightness.light
                  ? Theme.of(tester.element(brand)).colorScheme.inverseSurface
                  : null,
            );
            await tester.tap(
              find.text(language == 'ar' ? 'مشروع جديد' : 'New Project'),
            );
            await tester.tap(
              find.text(language == 'ar' ? 'فتح مشروع' : 'Open Project'),
            );
            expect((news, opens), (1, 1));
            final restore = find.text(language == 'ar' ? 'استعادة' : 'Restore');
            await tester.ensureVisible(restore);
            await tester.tap(restore);
            expect(restores, 1);
            final field = find.byType(TextField);
            await tester.ensureVisible(field);
            await tester.enterText(field, 'Beta');
            await tester.pump();
            expect(find.text('Beta', skipOffstage: false), findsNWidgets(2));
            expect(
              find.text('Alpha'),
              findsOneWidget,
            ); // recovery remains unaffected
            await tester.enterText(field, 'missing');
            await tester.pump();
            expect(
              find.text(
                language == 'ar'
                    ? 'لا توجد مشاريع مطابقة للبحث'
                    : 'No matching projects',
              ),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
            await tester.pumpAndSettle();
          },
        );
      }
    }
  }

  testWidgets('reference home capture with real shared preview rendering', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final projects = [
      fixture('EP01_01_Scene 7'),
      fixture('EP01_01_Scene 6'),
      fixture('EP01_01_Scene 1'),
    ];
    final cubit = RecentProjectsCubit(
      read: () async => projects,
      write: (_, {bool reorder = false}) async {},
      path: (_) async => '/Downloads/Episode 01',
    );
    await cubit.load();
    addTearDown(cubit.close);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: MBSketchThemes.build(
          Brightness.dark,
          'ar',
          AppearancePalette.reference,
        ),
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: HomePage(
              recentProjects: cubit,
              onNew: () {},
              onOpen: () {},
              onRecover: () {},
              recovery: projects[1],
              onOpenRecent: (_) async {},
              onReveal: (_) async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await tester.pumpAndSettle();
    expect(find.byType(ProjectPreview), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('artifacts/review/reference-home/home-ar-1440.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
    await tester.pumpWidget(const SizedBox());
  });
}
