import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_cubit.dart';

import 'package:mbsketch/features/drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';

Future<void> showFavoritesToolbar(
  WidgetTester tester, {
  required ({String locale, double width, bool dark}) config,
  required GlobalKey snapshot,
  required DrawingCubit cubit,
  required VoidCallback onCanvasTap,
}) async {
  await tester.pumpWidget(
    RepaintBoundary(
      key: snapshot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: Locale(config.locale),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          useMaterial3: false,
          colorSchemeSeed: const Color(0xff2563eb),
          brightness: config.dark ? Brightness.dark : Brightness.light,
          visualDensity: VisualDensity.compact,
          fontFamily: 'Inter',
          fontFamilyFallback: const ['Tajawal'],
        ),
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: onCanvasTap,
                  child: const ColoredBox(color: Colors.transparent),
                ),
              ),
              Positioned(
                bottom: 8,
                left: 8,
                right: 8,
                child: Center(child: DrawingToolbar(cubit: cubit)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> captureFavorites(
  WidgetTester tester,
  GlobalKey snapshot,
  String locale,
  double width,
) async {
  final directory = Platform.environment['MBSKETCH_FAVORITES_REVIEW'];
  if (directory != null) {
    await tester.runAsync(() async {
      final boundary =
          snapshot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      try {
        await Directory(directory).create(recursive: true);
        await File('$directory/$locale-${width.toInt()}.png').writeAsBytes(
          (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
      } finally {
        image.dispose();
      }
    });
  }
}
