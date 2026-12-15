// Native rendering check for product branding and accessible source notices.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:mbsketch/features/app_info/presentation/app_info/app_info_page.dart';
import 'package:mbsketch/features/app_info/data/app_info_repository_impl.dart';
import 'package:mbsketch/features/app_info/domain/app_info_snapshot.dart';
import 'package:mbsketch/features/design_system/presentation/typography/app_text.dart';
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
  final repository = AppInfoRepositoryImpl();
  final installed = await repository.readInstalledVersion();
  if (installed == null) {
    throw StateError('Installed package metadata unavailable');
  }
  const expectedVersion = String.fromEnvironment('EXPECTED_APP_VERSION');
  const expectedBuild = String.fromEnvironment('EXPECTED_APP_BUILD');
  if ((expectedVersion.isNotEmpty && installed.version != expectedVersion) ||
      (expectedBuild.isNotEmpty && installed.buildNumber != expectedBuild)) {
    throw StateError('Unexpected installed package: ${installed.fullVersion}');
  }
  final releases = await repository.readReleaseHistory();
  final output = await Directory.systemTemp.createTemp('mbsketch-branding-qa-');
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
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: MBSketchThemes.build(
              locale == 'en' ? Brightness.light : Brightness.dark,
              locale,
              AppearancePalette.reference,
            ),
            home: AppInfoPage(
              info: AppInfoSnapshot(
                releases: releases,
                installedVersion: installed,
              ),
            ),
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
      if (!texts.any((text) => text.endsWith(' ${installed.version}')) ||
          !texts.any((text) => text.endsWith(' ${installed.buildNumber}'))) {
        throw StateError('About does not show installed package metadata');
      }
      await capture(key, '${output.path}/about-$locale.png');
      ListTile? licenses;
      void findTile() => visit(WidgetsBinding.instance.rootElement!, (element) {
        if (element.widget case ListTile(:final title)) {
          if (title is AppText &&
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
      if (!legal.contains(installed.fullVersion)) {
        throw StateError('Licenses do not show installed package metadata');
      }
      await capture(key, '${output.path}/licenses-$locale.png');
      checked.add(locale);
    }
    await File('${output.path}/validation.json').writeAsString(
      jsonEncode({
        'locales': checked,
        'installedVersion': installed.version,
        'installedBuild': installed.buildNumber,
        'catalogVersion': releases.firstOrNull?.version,
        'catalogBuild': releases.firstOrNull?.build,
        'aboutUsesProductBranding': true,
        'sourceAttributionRetainedInLicenses': true,
      }),
    );
    stdout.writeln('Native branding and license checks passed: ${output.path}');
    if (!const bool.fromEnvironment('MBSKETCH_REVIEW_HOLD')) exit(0);
  } catch (error, stack) {
    stderr.writeln('$error\n$stack');
    exit(1);
  }
}
