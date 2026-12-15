import 'package:flutter/material.dart';

import '../../../appearance/presentation/appearance/appearance_cubit.dart';
import '../branding/brand_logo.dart';

/// Interface colors only. Project backgrounds/ink and export are independent.
abstract final class ReferenceThemeTokens {
  // Unobstructed reference background mode: RGB(27, 27, 27), 395,220 pixels.
  // Sampling regions/method are recorded in reference-startup/palette-sampling.
  static const base = Color(0xff1b1b1b);
  static const wordmarkMb = Color(0xffeeebe9);
  static const wordmarkSketch = Color(0xffbaa7fd);
  static const drawnLine = Color(0xffad99f2);
  static const pencil = Color(0xff9f8be0);
  static const startupCaption = Color(0xff959595);

  // Light mode is explicitly derived for legibility, not an image-match claim.
  static final lightBackground = Color.lerp(base, Colors.white, .94)!;
  static final lightAccent = Color.lerp(wordmarkSketch, base, .58)!;
  static const raisedBlend = .04;
  static const secondaryBlend = .08;
  static const borderBlend = .22;
  static const hoverAlpha = .08;
  static const focusAlpha = .12;
  static const selectionAlpha = .24;
  static const primaryShadeBlend = .18;

  static Color surface(Color base, Color foreground, double opacity) =>
      Color.alphaBlend(foreground.withValues(alpha: opacity), base);
}

/// Sampled charcoal chrome for the approved editor design. Startup and home
/// retain their existing reference palette; document colors are independent.
abstract final class EditorThemeTokens {
  static const background = Color(0xff22252b);
}

abstract final class MBSketchThemes {
  // Preserve the original canvas workspace color for the classic palette.
  static const classicBoardSurround = Color(0xff808080);

  /// Editor workspace only; the project background and renderer are unchanged.
  static Color boardSurround(ThemeData theme, AppearancePalette palette) =>
      palette == AppearancePalette.classic
      ? classicBoardSurround
      : theme.scaffoldBackgroundColor;

  static ThemeData build(
    Brightness brightness,
    String language,
    AppearancePalette palette, {
    bool workspace = false,
  }) {
    final original = classic(brightness, language);
    if (palette == AppearancePalette.classic) return original;
    final dark = brightness == Brightness.dark;
    final background = dark
        ? workspace
              ? EditorThemeTokens.background
              : ReferenceThemeTokens.base
        : ReferenceThemeTokens.lightBackground;
    final foreground = dark
        ? ReferenceThemeTokens.wordmarkMb
        : ReferenceThemeTokens.base;
    final raised = ReferenceThemeTokens.surface(
      background,
      foreground,
      ReferenceThemeTokens.raisedBlend,
    );
    final secondary = ReferenceThemeTokens.surface(
      background,
      foreground,
      ReferenceThemeTokens.secondaryBlend,
    );
    final border = ReferenceThemeTokens.surface(
      background,
      foreground,
      ReferenceThemeTokens.borderBlend,
    );
    final interaction = foreground.withValues(
      alpha: ReferenceThemeTokens.hoverAlpha,
    );
    final scheme =
        ColorScheme.fromSeed(
          seedColor: ReferenceThemeTokens.wordmarkSketch,
          brightness: brightness,
        ).copyWith(
          primary: dark
              ? ReferenceThemeTokens.wordmarkSketch
              : ReferenceThemeTokens.lightAccent,
          onPrimary: dark
              ? ReferenceThemeTokens.base
              : ReferenceThemeTokens.lightBackground,
          surface: background,
          onSurface: foreground,
          surfaceContainerLowest: background,
          surfaceContainerLow: raised,
          surfaceContainer: secondary,
          surfaceContainerHigh: secondary,
          surfaceContainerHighest: secondary,
          outline: border,
          outlineVariant: border,
        );
    return original.copyWith(
      colorScheme: scheme,
      primaryColor: scheme.primary,
      primaryColorDark: Color.alphaBlend(
        ReferenceThemeTokens.base.withValues(
          alpha: ReferenceThemeTokens.primaryShadeBlend,
        ),
        scheme.primary,
      ),
      primaryColorLight: Color.alphaBlend(
        ReferenceThemeTokens.wordmarkMb.withValues(
          alpha: ReferenceThemeTokens.primaryShadeBlend,
        ),
        scheme.primary,
      ),
      secondaryHeaderColor: secondary,
      tabBarTheme: original.tabBarTheme.copyWith(
        indicatorColor: scheme.primary,
      ),
      splashColor: scheme.primary.withValues(
        alpha: ReferenceThemeTokens.focusAlpha,
      ),
      textTheme: original.textTheme.apply(
        bodyColor: foreground,
        displayColor: foreground,
      ),
      primaryTextTheme: original.primaryTextTheme.apply(
        bodyColor: scheme.onPrimary,
        displayColor: scheme.onPrimary,
      ),
      iconTheme: original.iconTheme.copyWith(color: foreground),
      primaryIconTheme: original.primaryIconTheme.copyWith(
        color: scheme.onPrimary,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(
          alpha: ReferenceThemeTokens.selectionAlpha,
        ),
        selectionHandleColor: scheme.primary,
      ),
      buttonTheme: original.buttonTheme.copyWith(
        buttonColor: scheme.primary,
        colorScheme: scheme,
        textTheme: ButtonTextTheme.primary,
      ),
      scaffoldBackgroundColor: background,
      canvasColor: background,
      cardColor: raised,
      dividerColor: border,
      hoverColor: interaction,
      focusColor: foreground.withValues(alpha: ReferenceThemeTokens.focusAlpha),
      highlightColor: interaction,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: foreground,
      ),
      dialogTheme: DialogThemeData(backgroundColor: raised),
      popupMenuTheme: PopupMenuThemeData(color: raised),
      drawerTheme: DrawerThemeData(backgroundColor: background),
      inputDecorationTheme: original.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: secondary,
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: border),
        ),
      ),
    );
  }

  /// Exact previous ThemeData definition, including intentionally unused locale
  /// argument, fonts, density, spacing and tooltip delay.
  static ThemeData classic(Brightness brightness, String language) => ThemeData(
    useMaterial3: false,
    brightness: brightness,
    fontFamily: 'Inter',
    fontFamilyFallback: const ['Tajawal', 'Noto Sans Arabic', 'Noto Sans'],
    colorSchemeSeed: BrandPalette.blue,
    visualDensity: VisualDensity.compact,
    scaffoldBackgroundColor: brightness == Brightness.dark
        ? const Color(0xff202020)
        : const Color(0xfff5f5f5),
    inputDecorationTheme: const InputDecorationTheme(
      isDense: true,
      border: OutlineInputBorder(),
      contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
    ),
    tooltipTheme: const TooltipThemeData(
      waitDuration: Duration(milliseconds: 500),
    ),
  );
}
