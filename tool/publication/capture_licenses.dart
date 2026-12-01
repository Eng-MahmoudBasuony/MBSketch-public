// Native rendering check for product branding and accessible source notices.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mbsketch/features/appearance/application/appearance_cubit.dart';
import 'package:mbsketch/features/app_info/presentation/app_info/app_info_page.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';

void visit(Element node, void Function(Element) action) {
  if (node.widget case Offstage(offstage: true)) return;
  action(node);
  node.visitChildren((child) => visit(child, action));
}

Future<void> capture(GlobalKey key, String path) async {
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.5);
  try {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(path).writeAsBytes(png!.buffer.asUint8List());
  } finally {
    image.dispose();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final releases =
      (jsonDecode(await rootBundle.loadString('assets/releases/history.json'))
              as List)
          .map((value) => ReleaseEntry.fromJson(value as Map<String, dynamic>))
          .toList();
  final output = await Directory(
    '${Directory.systemTemp.path}/mbsketch-branding-qa',
  ).create(recursive: true);
  final checked = <String>[];
  try {
    for (final locale in ['en', 'ar']) {
      final key = GlobalKey();
      runApp(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            key: ValueKey(locale),
            debugShowCheckedModeBanner: false,
            locale: Locale(locale),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: MBSketchThemes.build(
              locale == 'en' ? Brightness.light : Brightness.dark,
              locale,
              AppearancePalette.reference,
            ),
            home: AppInfoPage(releases: releases, history: false),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      final texts = <String>[];
      visit(WidgetsBinding.instance.rootElement!, (element) {
        if (element.widget case Text(:final data)) texts.add(data ?? '');
      });
      if (texts.any((text) => text.contains('OpenDoodler'))) {
        throw StateError(
          'Upstream notice unexpectedly appears in product About branding',
        );
      }
      await capture(key, '${output.path}/about-$locale.png');
      ListTile? licenses;
      void findTile() => visit(WidgetsBinding.instance.rootElement!, (element) {
        if (element.widget case ListTile(:final title)) {
          if (title is Text &&
              title.data ==
                  (locale == 'en'
                      ? 'Open-source licenses'
                      : 'تراخيص المصادر المفتوحة')) {
            licenses = element.widget as ListTile;
          }
        }
      });
      findTile();
      if (licenses == null) {
        visit(WidgetsBinding.instance.rootElement!, (element) {
          if (element is StatefulElement && element.state is ScrollableState) {
            final position = (element.state as ScrollableState).position;
            position.jumpTo(position.maxScrollExtent);
          }
        });
        await Future<void>.delayed(const Duration(milliseconds: 200));
        findTile();
      }
      if (licenses?.onTap == null) throw StateError('License action missing');
      licenses!.onTap!();
      await Future<void>.delayed(const Duration(seconds: 2));
      final legal = <String>[];
      visit(WidgetsBinding.instance.rootElement!, (element) {
        if (element.widget case Text(:final data)) legal.add(data ?? '');
      });
      if (!legal.any(
        (text) => text.contains('OpenDoodler') && text.contains('AGPL-3.0'),
      )) {
        throw StateError('Required source notice missing in licenses');
      }
      await capture(key, '${output.path}/licenses-$locale.png');
      checked.add(locale);
    }
    await File('${output.path}/validation.json').writeAsString(
      jsonEncode({
        'locales': checked,
        'version': releases.first.version,
        'aboutUsesProductBranding': true,
        'sourceAttributionRetainedInLicenses': true,
      }),
    );
    stdout.writeln('Native branding and license checks passed: ${output.path}');
    exit(0);
  } catch (error, stack) {
    stderr.writeln('$error\n$stack');
    exit(1);
  }
}
