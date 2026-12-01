import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/widgets/native_app_menu.dart';

Iterable<PlatformMenuItem> flatten(List<PlatformMenuItem> items) sync* {
  for (final item in items) {
    yield item;
    if (item is PlatformMenu) yield* flatten(item.menus);
    if (item is PlatformMenuItemGroup) yield* flatten(item.members);
  }
}

void main() {
  for (final invokeCachedAction in [false, true]) {
    testWidgets(
      'deactivated focused fields are safe during rebuild and cached action: $invokeCachedAction',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('flutter/menu'),
          (_) async => null,
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            const MethodChannel('flutter/menu'),
            null,
          ),
        );
        final focus = FocusNode();
        final controller = TextEditingController(text: 'Package Dependency');
        late StateSetter update;
        var showField = true,
            sawDetachedMountedFocus = false,
            editorSelections = 0;
        VoidCallback? cachedSelectAll;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  update = setState;
                  return Column(
                    children: [
                      if (showField)
                        TextField(focusNode: focus, controller: controller),
                      Builder(
                        builder: (context) {
                          if (focus.context case final Element target
                              when !showField) {
                            sawDetachedMountedFocus =
                                target.mounted &&
                                target.renderObject?.attached != true;
                            if (invokeCachedAction) cachedSelectAll?.call();
                          }
                          return NativeAppMenu(
                            commands: {'Select All': () => editorSelections++},
                            child: const SizedBox(),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
        PlatformMenuItem selectAll() => flatten(
          tester.widget<PlatformMenuBar>(find.byType(PlatformMenuBar)).menus,
        ).firstWhere((item) => item.label == 'Select All');
        cachedSelectAll = selectAll().onSelected;
        expect(cachedSelectAll, isNotNull);
        update(() => showField = false);
        await tester.pump();
        expect(sawDetachedMountedFocus, isTrue);
        expect(tester.takeException(), isNull);
        expect(editorSelections, 0);
        await tester.pumpAndSettle();
        update(() => showField = true);
        await tester.pumpAndSettle();
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
        selectAll().onSelected!();
        await tester.pump();
        expect(
          controller.selection,
          TextSelection(baseOffset: 0, extentOffset: controller.text.length),
        );
        expect(editorSelections, 0);
        await tester.pumpWidget(const SizedBox());
        cachedSelectAll!();
        expect(tester.takeException(), isNull);
        focus.dispose();
        controller.dispose();
        debugDefaultTargetPlatformOverride = null;
      },
    );
  }
  testWidgets(
    'native menus dispatch editor commands, preserve text edits and block modal actions',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('flutter/menu'),
        (_) async => null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('flutter/menu'),
          null,
        ),
      );
      final controller = TextEditingController(text: 'Arabic العربية');
      var selected = 0, deleted = 0;
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: NativeAppMenu(
            commands: {
              'Select All': () => selected++,
              'Delete': () => deleted++,
              'Save Project': null,
            },
            child: Scaffold(body: TextField(controller: controller)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      PlatformMenuItem item(String label) => flatten(
        tester
            .widget<PlatformMenuBar>(
              find.byType(PlatformMenuBar, skipOffstage: false),
            )
            .menus,
      ).firstWhere((i) => i.label == label);
      expect(item('Save Project').onSelected, isNull);
      item('Select All').onSelected!();
      expect(selected, 1);
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      item('Select All').onSelected!();
      await tester.pump();
      expect(
        controller.selection,
        TextSelection(baseOffset: 0, extentOffset: controller.text.length),
      );
      expect(selected, 1);
      expect(item('Delete').onSelected, isNull);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      navigator.currentState!.push<void>(
        MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('Information')),
        ),
      );
      await tester.pumpAndSettle();
      expect(item('Delete').onSelected, isNull);
      expect(deleted, 0);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(item('Delete').onSelected, isNotNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      debugDefaultTargetPlatformOverride = null;
    },
  );
}
