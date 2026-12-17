import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> focusTrace(
  WidgetTester tester,
  String target,
  bool cross,
  String step,
  FocusNode Function() targetFocus,
  Finder Function(String) field,
  TextEditingController text,
  int color,
) {
  final primary = FocusManager.instance.primaryFocus;
  final context = primary?.context;
  final ancestors = <String>[];
  final contents = <String>[];
  void describe(Element e) {
    final w = e.widget;
    if (w is Text && w.data != null) contents.add(w.data!);
    if (w is Container &&
        w.constraints?.maxWidth == 36 &&
        w.decoration is BoxDecoration) {
      contents.add(
        'swatch:${(w.decoration as BoxDecoration).color?.toARGB32()}',
      );
    }
    e.visitChildElements(describe);
  }

  if (primary is! FocusScopeNode && context is Element) {
    context.visitChildElements(describe);
  }
  context?.visitAncestorElements((element) {
    ancestors.add(element.widget.runtimeType.toString());
    return ancestors.length < 8;
  });
  return {
    'target': target,
    'cross': cross,
    'step': step,
    'targetFocus': targetFocus().hasFocus,
    'primaryLabel': primary?.debugLabel,
    'primaryType': primary.runtimeType.toString(),
    'textFocused': tester
        .widget<EditableText>(field('text'))
        .focusNode
        .hasFocus,
    'sizeFocused': tester
        .widget<EditableText>(field('size'))
        .focusNode
        .hasFocus,
    'inputConnected': tester.testTextInput.hasAnyClients,
    'ancestors': ancestors,
    'focusContents': contents,
    'color': color,
    'selection': [text.selection.baseOffset, text.selection.extentOffset],
  };
}

Future<void> saveTrace(
  WidgetTester tester,
  String language,
  double width,
  List<Map<String, Object?>> rows,
) async {
  final output = Platform.environment['MBSKETCH_FOCUS_CAPTURE'];
  if (output != null) {
    await tester.runAsync(() async {
      await Directory(output).create(recursive: true);
      await File('$output/$language-${width.toInt()}.json')
          .writeAsString(jsonEncode(rows));
    });
  }
}
