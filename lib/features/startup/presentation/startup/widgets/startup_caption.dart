part of '../startup_view.dart';

class _StartupCaption extends StatelessWidget {
  const _StartupCaption({
    required this.artwork,
    required this.error,
    required this.onRetry,
    required this.constraints,
  });
  final StartupArtwork artwork;
  final String? error;
  final VoidCallback? onRetry;
  final BoxConstraints constraints;
  @override
  Widget build(BuildContext context) {
    const reference = StartupIllustrationGeometry.size;
    final scale = math.min(
      constraints.maxWidth / reference.width,
      constraints.maxHeight / reference.height,
    );
    final top = (constraints.maxHeight - reference.height * scale) / 2;
    final captionTop = top + StartupIllustrationGeometry.liveCaptionTop * scale;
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
          fontSize: captionFontSize,
          height: 1.3,
          color: ReferenceThemeTokens.startupCaption,
        ),
      ),
    );
    if (captionArtwork) {
      return Positioned(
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
      );
    }
    if (error == null) {
      return Positioned(
        top: captionTop,
        left: 16,
        right: 16,
        child: Column(mainAxisSize: MainAxisSize.min, children: [status]),
      );
    }
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, math.max(24, captionTop), 24, 24),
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
    );
  }
}
