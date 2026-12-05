import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/artwork.dart';
import 'layer_header.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Borrows cached artwork. Geometry, timing and selection edits retain the
/// future; only a changed artwork key invalidates it. No image ownership here.
class LayerArtworkPreview extends StatefulWidget {
  const LayerArtworkPreview({
    super.key,
    required this.graphic,
    required this.artworks,
    this.height = 64,
    this.actions = false,
    this.onReveal,
  });
  final Graphic graphic;
  final ArtworkStore artworks;
  final double height;
  final bool actions;
  final VoidCallback? onReveal;
  @override
  State<LayerArtworkPreview> createState() => _LayerArtworkPreviewState();
}

class _LayerArtworkPreviewState extends State<LayerArtworkPreview> {
  late Future<Artwork> artwork;
  void prepare() {
    artwork = widget.artworks.load(widget.graphic);
  }

  @override
  void initState() {
    super.initState();
    prepare();
  }

  @override
  void didUpdateWidget(LayerArtworkPreview old) {
    super.didUpdateWidget(old);
    if (old.artworks != widget.artworks ||
        !identical(old.graphic, widget.graphic)) {
      prepare();
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    child: Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: FutureBuilder<Artwork>(
              future: artwork,
              builder: (context, snapshot) => snapshot.hasData
                  ? CustomPaint(painter: LayerThumbnailPainter(snapshot.data!))
                  : const Center(child: Icon(Icons.image_outlined)),
            ),
          ),
        ),
        if (widget.actions)
          Positioned(
            top: 0,
            right: 0,
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: context.l10n.enlargeElement,
                    icon: const Icon(Icons.zoom_in, size: 18),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (ctx) => AppDialog.surface(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: AppText(widget.graphic.name),
                                      ),
                                      AppIconButton(
                                        tooltip: ctx.l10n.close,
                                        onPressed: () => Navigator.pop(ctx),
                                        icon: const Icon(Icons.close),
                                      ),
                                    ],
                                  ),
                                  LayerArtworkPreview(
                                    graphic: widget.graphic,
                                    artworks: widget.artworks,
                                    height: 300,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  AppIconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: context.l10n.showOnBoard,
                    icon: const Icon(Icons.my_location, size: 18),
                    onPressed: widget.onReveal,
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
