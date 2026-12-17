part of '../home_page.dart';

class WelcomeHeader extends StatelessWidget {
  const WelcomeHeader({
    super.key,
    required this.onNew,
    required this.onOpen,
    this.onVideo,
    this.videoEnabled = true,
  });
  final VoidCallback? onNew, onOpen;
  final VoidCallback? onVideo;
  final bool videoEnabled;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= HomeLayout.wide;
      // Consume the marker into styled spans before rendering the slogan.
      const highlightMarker = '\uFFFC';
      final welcome = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: HomeBrand(),
          ),
          const SizedBox(height: 16),
          AppText.rich(
            TextSpan(
              children: context.l10n
                  .ideas(highlightMarker)
                  .split(highlightMarker)
                  .asMap()
                  .entries
                  .expand(
                    (part) => <InlineSpan>[
                      if (part.key > 0)
                        TextSpan(
                          text: context.l10n.startLine,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      TextSpan(text: part.value),
                    ],
                  )
                  .toList(),
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          AppText(
            context.l10n.turnIdeasIntoDrawnVideo,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          ProjectStartActions(
            onNew: onNew,
            onOpen: onOpen,
            onVideo: onVideo,
            videoEnabled: videoEnabled,
          ),
        ],
      );
      final board = ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AppImage.asset(
          HomeLayout.boardAsset,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
        ),
      );
      if (!wide) {
        return Column(
          children: [
            welcome,
            const SizedBox(height: 24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: board,
            ),
          ],
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(child: welcome),
            const SizedBox(width: 48),
            Expanded(child: board),
          ],
        ),
      );
    },
  );
}
