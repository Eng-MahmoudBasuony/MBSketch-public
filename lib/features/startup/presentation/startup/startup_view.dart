import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/startup_artwork.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/theme/mbsketch_themes.dart';
import 'widgets/startup_illustration.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';

const _readyFadeDuration = Duration(milliseconds: 160);

/// Displays borrowed lightweight artwork and sends intents. No initialization,
/// audio, settings persistence, project renderer or timing coordination lives here.
class StartupView extends StatelessWidget {
  const StartupView({
    super.key,
    required this.artwork,
    this.error,
    this.onRetry,
    this.motionDone = false,
    this.preparationReady = true,
    this.onMotion,
    this.onBegin,
    this.onProgress,
    this.onComplete,
  });
  final StartupArtwork artwork;
  final String? error;
  final VoidCallback? onRetry;
  final bool motionDone;
  final bool preparationReady;
  final ValueChanged<double>? onMotion;
  final ValueChanged<bool>? onBegin;
  final ValueChanged<double>? onProgress;
  final VoidCallback? onComplete;

  @override
  Widget build(BuildContext context) => Material(
    color: ReferenceThemeTokens.base,
    child: LayoutBuilder(
      builder: (context, constraints) {
        const reference = StartupIllustrationGeometry.size;
        final scale = math.min(
          constraints.maxWidth / reference.width,
          constraints.maxHeight / reference.height,
        );
        final top = (constraints.maxHeight - reference.height * scale) / 2;
        final captionTop =
            top + StartupIllustrationGeometry.liveCaptionTop * scale;
        final captionFontSize = math.max(
          StartupIllustrationGeometry.minimumCaptionFontSize,
          StartupIllustrationGeometry.captionFontSize * scale,
        );
        final captionArtwork =
            error == null &&
            Localizations.localeOf(context).languageCode == 'ar' &&
            MediaQuery.textScalerOf(context).scale(captionFontSize) ==
                captionFontSize &&
            StartupIllustrationGeometry.captionFontSize * scale >=
                StartupIllustrationGeometry.minimumCaptionFontSize &&
            artwork.caption != null;
        final status = Semantics(
          liveRegion: true,
          child: AppText(
            error == null
                ? context.l10n.preparingDrawingSpace
                : context.l10n.unablePrepareDrawingSpace,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium!.copyWith(
              fontFamily: 'Tajawal',
              fontWeight: FontWeight.w400,
              fontSize: math.max(
                StartupIllustrationGeometry.minimumCaptionFontSize,
                StartupIllustrationGeometry.captionFontSize * scale,
              ),
              height: 1.3,
              color: ReferenceThemeTokens.startupCaption,
            ),
          ),
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            StartupIllustration(
              artwork: artwork,
              stopped: motionDone || error != null,
              preparationReady: preparationReady,
              onMotion: onMotion,
              onBegin: onBegin,
              onProgress: onProgress,
              onComplete: onComplete,
            ),
            Semantics(label: 'MBSketch', child: const SizedBox.shrink()),
            if (captionArtwork)
              Positioned(
                top: top + StartupIllustrationGeometry.caption.top * scale,
                left:
                    (constraints.maxWidth - reference.width * scale) / 2 +
                    StartupIllustrationGeometry.caption.left * scale,
                width: StartupIllustrationGeometry.caption.width * scale,
                height: StartupIllustrationGeometry.caption.height * scale,
                child: Semantics(
                  liveRegion: true,
                  label: context.l10n.preparingDrawingSpace,
                  child: ExcludeSemantics(
                    child: AppImage.raw(
                      image: artwork.caption,
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              )
            else if (error == null)
              Positioned(
                top: captionTop,
                left: 16,
                right: 16,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [status],
                ),
              )
            else
              SafeArea(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    math.max(24, captionTop),
                    24,
                    24,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      status,
                      const SizedBox(height: 12),
                      AppText(
                        error!,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium!
                            .copyWith(color: ReferenceThemeTokens.wordmarkMb),
                      ),
                      if (onRetry != null) ...[
                        const SizedBox(height: 20),
                        AppButton.primaryIcon(
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh),
                          label: AppText(context.l10n.retry),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

/// Fades the ready destination only; the child is mounted immediately.
/// No startup resources or outgoing view are retained by this transition.
class StartupReadyTransition extends StatelessWidget {
  const StartupReadyTransition({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final reduceMotion = media.disableAnimations || media.accessibleNavigation;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduceMotion ? Duration.zero : _readyFadeDuration,
      curve: Curves.easeOut,
      child: child,
      builder: (context, opacity, child) => ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Opacity(opacity: opacity, child: child),
      ),
    );
  }
}
