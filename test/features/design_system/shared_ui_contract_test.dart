import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/design_system/presentation/buttons/app_button.dart';
import 'package:mbsketch/features/design_system/presentation/buttons/app_icon_button.dart';
import 'package:mbsketch/features/design_system/presentation/dialogs/app_dialog.dart';
import 'package:mbsketch/features/design_system/presentation/fields/app_text_field.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';
import 'package:mbsketch/features/design_system/presentation/typography/app_text.dart';

Widget _host(
  Widget child, {
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.light,
  double scale = 1,
  AppearancePalette palette = AppearancePalette.reference,
}) => MaterialApp(
  locale: locale,
  supportedLocales: const [Locale('en'), Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: MBSketchThemes.build(brightness, locale.languageCode, palette),
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(600, 600),
      textScaler: TextScaler.linear(scale),
    ),
    child: Scaffold(body: Center(child: child)),
  ),
);

Future<String> _pixels(
  WidgetTester tester,
  Widget child, {
  required Locale locale,
  required Brightness brightness,
  required double scale,
}) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    _host(
      RepaintBoundary(
        key: key,
        child: SizedBox(
          width: 300,
          height: 180,
          child: ColoredBox(
            color: Colors.white,
            child: Center(child: child),
          ),
        ),
      ),
      locale: locale,
      brightness: brightness,
      scale: scale,
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  return (await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    try {
      return sha256
          .convert(
            (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer
                .asUint8List(),
          )
          .toString();
    } finally {
      image.dispose();
    }
  }))!;
}

void main() {
  for (final locale in const [Locale('en'), Locale('ar')]) {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'text roles match native pixels $locale $brightness $scale',
          (tester) async {
            for (final role in [
              'inherited',
              'title',
              'body',
              'label',
              'caption',
            ]) {
              const data = 'شرح العربية English';
              Widget native(BuildContext context) {
                final theme = Theme.of(context).textTheme;
                return DefaultTextStyle(
                  style: const TextStyle(fontSize: 17, color: Colors.indigo),
                  child: Text(
                    data,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: switch (role) {
                      'title' => theme.titleMedium,
                      'body' => theme.bodyMedium,
                      'label' => theme.labelLarge,
                      'caption' => theme.bodySmall,
                      _ => null,
                    },
                  ),
                );
              }

              final Widget shared = switch (role) {
                'title' => const AppText.title(
                  data,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                'body' => const AppText.body(
                  data,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                'label' => const AppText.label(
                  data,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                'caption' => const AppText.caption(
                  data,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                _ => const AppText(
                  data,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              };
              final original = await _pixels(
                tester,
                Builder(builder: native),
                locale: locale,
                brightness: brightness,
                scale: scale,
              );
              final actual = await _pixels(
                tester,
                DefaultTextStyle(
                  style: const TextStyle(fontSize: 17, color: Colors.indigo),
                  child: shared,
                ),
                locale: locale,
                brightness: brightness,
                scale: scale,
              );
              expect(actual, original, reason: role);
            }
            const span = TextSpan(
              text: 'English ',
              children: [
                TextSpan(
                  text: 'العربية',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            );
            final original = await _pixels(
              tester,
              const Text.rich(span),
              locale: locale,
              brightness: brightness,
              scale: scale,
            );
            final actual = await _pixels(
              tester,
              const AppText.rich(span),
              locale: locale,
              brightness: brightness,
              scale: scale,
            );
            expect(actual, original);
          },
        );

        testWidgets(
          'button variants match native pixels $locale $brightness $scale',
          (tester) async {
            for (final variant in [
              'primary',
              'secondary',
              'text',
              'elevated',
              'tonalIcon',
            ]) {
              void press() {}
              const label = Text('حفظ Save');
              const icon = Icon(Icons.save);
              final Widget native = switch (variant) {
                'primary' => FilledButton(onPressed: press, child: label),
                'secondary' => OutlinedButton(onPressed: press, child: label),
                'text' => TextButton(onPressed: press, child: label),
                'elevated' => ElevatedButton(onPressed: press, child: label),
                _ => FilledButton.tonalIcon(
                  onPressed: press,
                  icon: icon,
                  label: label,
                ),
              };
              final Widget shared = switch (variant) {
                'primary' => AppButton.primary(onPressed: press, child: label),
                'secondary' => AppButton.secondary(
                  onPressed: press,
                  child: label,
                ),
                'text' => AppButton.text(onPressed: press, child: label),
                'elevated' => AppButton.elevated(
                  onPressed: press,
                  child: label,
                ),
                _ => AppButton.tonalIcon(
                  onPressed: press,
                  icon: icon,
                  label: label,
                ),
              };
              final expected = await _pixels(
                tester,
                native,
                locale: locale,
                brightness: brightness,
                scale: scale,
              );
              final actual = await _pixels(
                tester,
                shared,
                locale: locale,
                brightness: brightness,
                scale: scale,
              );
              expect(actual, expected, reason: variant);
            }
          },
        );
      }
    }
  }

  testWidgets(
    'busy button retains label geometry and suppresses repeated activation',
    (tester) async {
      var calls = 0;
      Widget button(bool loading) => AppButton.primary(
        loading: loading,
        onPressed: () => calls++,
        child: const AppText('Save'),
      );
      await tester.pumpWidget(_host(button(false)));
      final before = tester.getSize(find.byType(FilledButton));
      await tester.tap(find.text('Save'));
      expect(calls, 1);
      await tester.pumpWidget(_host(button(true)));
      await tester.pump();
      expect(tester.getSize(find.byType(FilledButton)), before);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.tap(find.byType(FilledButton));
      expect(calls, 1);
      await tester.pumpWidget(_host(button(false)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      expect(calls, 2);
    },
  );

  testWidgets('buttons retain native keyboard activation and borrowed focus', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var calls = 0;
    await tester.pumpWidget(
      _host(
        AppButton.primary(
          focusNode: focus,
          onPressed: () => calls++,
          child: const AppText('Save'),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(calls, 1);
    await tester.pumpWidget(const SizedBox());
    expect(() => focus.addListener(() {}), returnsNormally);
  });

  testWidgets(
    'input preserves selection, composing text and focus across parent rebuilds',
    (tester) async {
      final input = TextEditingController(text: 'draft');
      final focus = FocusNode();
      addTearDown(input.dispose);
      addTearDown(focus.dispose);
      Widget field() => AppTextField(
        key: const ValueKey('field'),
        controller: input,
        focusNode: focus,
        textDirection: TextDirection.ltr,
      );
      await tester.pumpWidget(_host(field()));
      await tester.tap(find.byType(TextField));
      await tester.pump();
      input.value = const TextEditingValue(
        text: 'typed draft',
        selection: TextSelection(baseOffset: 1, extentOffset: 4),
        composing: TextRange(start: 0, end: 5),
      );
      await tester.pump();
      final value = input.value;
      await tester.pumpWidget(
        _host(
          field(),
          locale: const Locale('ar'),
          brightness: Brightness.dark,
          scale: 2,
        ),
      );
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      expect(input.value, value);
      final native = tester.widget<TextField>(find.byType(TextField));
      expect(native.controller, same(input));
      expect(native.focusNode, same(focus));
      expect(native.textDirection, TextDirection.ltr);
      await tester.pumpWidget(const SizedBox());
      input.text = 'caller still owns this';
      expect(() => focus.addListener(() {}), returnsNormally);
    },
  );

  testWidgets(
    'form validation retains native field state and external controller ownership',
    (tester) async {
      final input = TextEditingController();
      addTearDown(input.dispose);
      final field = GlobalKey<FormFieldState<String>>();
      await tester.pumpWidget(
        _host(
          AppTextField.form(
            formFieldKey: field,
            controller: input,
            validator: (value) => value!.isEmpty ? 'Required' : null,
          ),
        ),
      );
      expect(field.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Required'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'valid');
      expect(field.currentState!.validate(), isTrue);
      await tester.pump();
      expect(find.text('Required'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      input.text = 'still owned';
    },
  );

  testWidgets('icon actions retain tooltip, toggle and disabled semantics', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _host(
        AppIconButton.outlined(
          tooltip: 'Toggle',
          isSelected: true,
          onPressed: () => calls++,
          icon: const Icon(Icons.check),
        ),
      ),
    );
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).isSelected,
      isTrue,
    );
    await tester.tap(find.byTooltip('Toggle'));
    expect(calls, 1);
    await tester.pumpWidget(
      _host(const AppIconButton(icon: Icon(Icons.check), onPressed: null)),
    );
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).onPressed,
      isNull,
    );
  });

  testWidgets('shared dialog retains route result and native actions', (
    tester,
  ) async {
    Object? result;
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => AppButton.text(
            onPressed: () async {
              result = await showDialog<String>(
                context: context,
                builder: (context) => AppDialog.alert(
                  title: const AppText('Title'),
                  content: const AppText('Content'),
                  actions: [
                    AppButton.text(
                      onPressed: () => Navigator.pop(context, 'closed'),
                      child: const AppText('Close'),
                    ),
                  ],
                ),
              );
            },
            child: const AppText('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(result, 'closed');
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
