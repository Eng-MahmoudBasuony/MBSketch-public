import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'platform/app_file_image_provider_stub.dart'
    if (dart.library.io) 'platform/app_file_image_provider_io.dart';

enum _ImageKind {
  asset,
  network,
  memory,
  file,
  svgAsset,
  svgNetwork,
  svgMemory,
  svgString,
  raw,
}

/// UI images only; document artwork keeps the shared preview/export renderer.
/// Explicit source constructors preserve native decoding/cache behavior. The
/// component borrows RawImage handles and never disposes caller-owned images.
class AppImage extends StatelessWidget {
  const AppImage.asset(
    String this.source, {
    super.key,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.excludeFromSemantics = false,
    this.semanticLabel,
    this.gaplessPlayback = false,
    this.matchTextDirection = false,
    this.filterQuality = FilterQuality.medium,
    this.errorBuilder,
    this.frameBuilder,
    this.color,
    this.colorBlendMode,
    this.bundle,
    this.package,
    this.cacheWidth,
    this.cacheHeight,
    this.scale,
  }) : _kind = _ImageKind.asset,
       loadingBuilder = null,
       placeholderBuilder = null,
       colorFilter = null,
       headers = null,
       bytes = null,
       image = null;
  const AppImage.network(
    String this.source, {
    super.key,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.excludeFromSemantics = false,
    this.semanticLabel,
    this.gaplessPlayback = false,
    this.matchTextDirection = false,
    this.filterQuality = FilterQuality.medium,
    this.errorBuilder,
    this.frameBuilder,
    this.loadingBuilder,
    this.color,
    this.colorBlendMode,
    this.cacheWidth,
    this.cacheHeight,
    this.headers,
    this.scale,
  }) : _kind = _ImageKind.network,
       placeholderBuilder = null,
       colorFilter = null,
       bundle = null,
       package = null,
       bytes = null,
       image = null;
  const AppImage.memory(
    Uint8List this.bytes, {
    super.key,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.excludeFromSemantics = false,
    this.semanticLabel,
    this.gaplessPlayback = false,
    this.matchTextDirection = false,
    this.filterQuality = FilterQuality.medium,
    this.errorBuilder,
    this.frameBuilder,
    this.color,
    this.colorBlendMode,
    this.cacheWidth,
    this.cacheHeight,
    this.scale,
  }) : _kind = _ImageKind.memory,
       loadingBuilder = null,
       placeholderBuilder = null,
       colorFilter = null,
       bundle = null,
       package = null,
       headers = null,
       source = null,
       image = null;
  const AppImage.file(
    String this.source, {
    super.key,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.excludeFromSemantics = false,
    this.semanticLabel,
    this.gaplessPlayback = false,
    this.matchTextDirection = false,
    this.filterQuality = FilterQuality.medium,
    this.errorBuilder,
    this.frameBuilder,
    this.color,
    this.colorBlendMode,
    this.cacheWidth,
    this.cacheHeight,
    this.scale,
  }) : _kind = _ImageKind.file,
       loadingBuilder = null,
       placeholderBuilder = null,
       colorFilter = null,
       bundle = null,
       package = null,
       headers = null,
       bytes = null,
       image = null;
  const AppImage.svgAsset(
    String this.source, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.excludeFromSemantics = false,
    String? semanticsLabel,
    this.matchTextDirection = false,
    this.errorBuilder,
    this.placeholderBuilder,
    this.colorFilter,
    this.bundle,
    this.package,
  }) : _kind = _ImageKind.svgAsset,
       semanticLabel = semanticsLabel,
       gaplessPlayback = false,
       filterQuality = FilterQuality.medium,
       frameBuilder = null,
       loadingBuilder = null,
       color = null,
       colorBlendMode = null,
       cacheWidth = null,
       cacheHeight = null,
       headers = null,
       scale = null,
       bytes = null,
       image = null;
  const AppImage.svgNetwork(
    String this.source, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.excludeFromSemantics = false,
    String? semanticsLabel,
    this.matchTextDirection = false,
    this.errorBuilder,
    this.placeholderBuilder,
    this.colorFilter,
    this.headers,
  }) : _kind = _ImageKind.svgNetwork,
       semanticLabel = semanticsLabel,
       gaplessPlayback = false,
       filterQuality = FilterQuality.medium,
       frameBuilder = null,
       loadingBuilder = null,
       color = null,
       colorBlendMode = null,
       bundle = null,
       package = null,
       cacheWidth = null,
       cacheHeight = null,
       scale = null,
       bytes = null,
       image = null;
  const AppImage.svgMemory(
    Uint8List this.bytes, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.excludeFromSemantics = false,
    String? semanticsLabel,
    this.matchTextDirection = false,
    this.errorBuilder,
    this.placeholderBuilder,
    this.colorFilter,
  }) : _kind = _ImageKind.svgMemory,
       semanticLabel = semanticsLabel,
       gaplessPlayback = false,
       filterQuality = FilterQuality.medium,
       frameBuilder = null,
       loadingBuilder = null,
       color = null,
       colorBlendMode = null,
       bundle = null,
       package = null,
       cacheWidth = null,
       cacheHeight = null,
       headers = null,
       scale = null,
       source = null,
       image = null;
  const AppImage.svgString(
    String this.source, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.excludeFromSemantics = false,
    String? semanticsLabel,
    this.matchTextDirection = false,
    this.errorBuilder,
    this.placeholderBuilder,
    this.colorFilter,
  }) : _kind = _ImageKind.svgString,
       semanticLabel = semanticsLabel,
       gaplessPlayback = false,
       filterQuality = FilterQuality.medium,
       frameBuilder = null,
       loadingBuilder = null,
       color = null,
       colorBlendMode = null,
       bundle = null,
       package = null,
       cacheWidth = null,
       cacheHeight = null,
       headers = null,
       scale = null,
       bytes = null,
       image = null;
  const AppImage.raw({
    super.key,
    this.image,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.matchTextDirection = false,
    this.filterQuality = FilterQuality.low,
    this.color,
    this.colorBlendMode,
    this.scale,
  }) : _kind = _ImageKind.raw,
       excludeFromSemantics = false,
       semanticLabel = null,
       gaplessPlayback = false,
       errorBuilder = null,
       frameBuilder = null,
       loadingBuilder = null,
       placeholderBuilder = null,
       colorFilter = null,
       bundle = null,
       package = null,
       cacheWidth = null,
       cacheHeight = null,
       headers = null,
       source = null,
       bytes = null;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final AlignmentGeometry alignment;
  final bool excludeFromSemantics;
  final String? semanticLabel;
  final bool gaplessPlayback;
  final bool matchTextDirection;
  final FilterQuality filterQuality;
  final ImageErrorWidgetBuilder? errorBuilder;
  final ImageFrameBuilder? frameBuilder;
  final ImageLoadingBuilder? loadingBuilder;
  final WidgetBuilder? placeholderBuilder;
  final Color? color;
  final BlendMode? colorBlendMode;
  final ColorFilter? colorFilter;
  final AssetBundle? bundle;
  final String? package;
  final int? cacheWidth;
  final int? cacheHeight;
  final Map<String, String>? headers;
  final double? scale;
  final String? source;
  final Uint8List? bytes;
  final ui.Image? image;
  final _ImageKind _kind;

  @override
  Widget build(BuildContext context) {
    return switch (_kind) {
      _ImageKind.asset => _raster(
        scale == null
            ? AssetImage(source!, bundle: bundle, package: package)
            : ExactAssetImage(
                source!,
                scale: scale!,
                bundle: bundle,
                package: package,
              ),
      ),
      _ImageKind.memory => _raster(MemoryImage(bytes!, scale: scale ?? 1.0)),
      _ImageKind.network => _raster(
        NetworkImage(source!, scale: scale ?? 1.0, headers: headers),
      ),
      _ImageKind.file => _raster(
        appFileImageProvider(source!, scale: scale ?? 1.0),
      ),
      _ImageKind.svgAsset => _svg(
        SvgAssetLoader(source!, assetBundle: bundle, packageName: package),
      ),
      _ImageKind.svgNetwork => _svg(
        SvgNetworkLoader(source!, headers: headers),
      ),
      _ImageKind.svgMemory => _svg(SvgBytesLoader(bytes!)),
      _ImageKind.svgString => _svg(SvgStringLoader(source!)),
      _ImageKind.raw => RawImage(
        image: image,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        filterQuality: filterQuality,
        color: color,
        colorBlendMode: colorBlendMode,
        matchTextDirection: matchTextDirection,
        scale: scale ?? 1.0,
      ),
    };
  }

  Image _raster(ImageProvider provider) => Image(
    image: ResizeImage.resizeIfNeeded(cacheWidth, cacheHeight, provider),
    loadingBuilder: loadingBuilder,
    width: width,
    height: height,
    fit: fit,
    alignment: alignment,
    excludeFromSemantics: excludeFromSemantics,
    semanticLabel: semanticLabel,
    gaplessPlayback: gaplessPlayback,
    matchTextDirection: matchTextDirection,
    filterQuality: filterQuality,
    errorBuilder: errorBuilder,
    frameBuilder: frameBuilder,
    color: color,
    colorBlendMode: colorBlendMode,
  );
  SvgPicture _svg(BytesLoader loader) => SvgPicture(
    loader,
    width: width,
    height: height,
    fit: fit ?? BoxFit.contain,
    alignment: alignment,
    excludeFromSemantics: excludeFromSemantics,
    matchTextDirection: matchTextDirection,
    colorFilter: colorFilter,
    placeholderBuilder: placeholderBuilder,
    semanticsLabel: semanticLabel,
    errorBuilder: errorBuilder == null
        ? null
        : (context, error, stack) => errorBuilder!(context, error, stack),
  );
}
