import 'package:flutter/material.dart';

import '../../../../../core/rendering/svg_paint.dart';
import '../../../../design_system/presentation/images/app_image.dart';

/// Source-faithful thumbnails for SVGs whose styles need the same normalization
/// as final artwork. Each mounted owner prepares once per asset and bundle.
class BuiltInAssetPreview extends StatefulWidget {
  const BuiltInAssetPreview({super.key, required this.asset});

  final String asset;

  @override
  State<BuiltInAssetPreview> createState() => _BuiltInAssetPreviewState();
}

class _BuiltInAssetPreviewState extends State<BuiltInAssetPreview> {
  AssetBundle? _bundle;
  String? _asset;
  Future<({String svg, Size size})>? _source;

  void _refresh() {
    final bundle = DefaultAssetBundle.of(context);
    if (identical(bundle, _bundle) && widget.asset == _asset) return;
    _bundle = bundle;
    _asset = widget.asset;
    final asset = widget.asset;
    _source = Future<String>.sync(() => bundle.loadString(asset))
        .then((source) async {
          final paint = SvgPaint(source, <String>{});
          final decoded = await paint.load();
          try {
            return (svg: paint.source, size: decoded.size);
          } finally {
            decoded.picture.dispose();
          }
        });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refresh();
  }

  @override
  void didUpdateWidget(BuiltInAssetPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    _refresh();
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<({String svg, Size size})>(
        future: _source,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox.expand();
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Icon(Icons.broken_image_outlined));
          }
          final artwork = snapshot.data!;
          return SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: artwork.size.width,
                height: artwork.size.height,
                child: AppImage.svgString(
                  artwork.svg,
                  width: artwork.size.width,
                  height: artwork.size.height,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          );
        },
      );
}
