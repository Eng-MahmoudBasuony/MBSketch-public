import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/startup_artwork.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/theme/mbsketch_themes.dart';
import 'widgets/startup_illustration.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';

part 'widgets/startup_caption.dart';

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
            _StartupCaption(
              artwork: artwork,
              error: error,
              onRetry: onRetry,
              constraints: constraints,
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
