import 'project.dart';
import 'raster_artwork.dart';

const imageElementKey = 'FlutterImageElement';

/// Opt-in behavior: old reference rasters retain their existing reveal rules.
class ImageElement {
  const ImageElement({
    this.entrance,
    this.fadeIn = false,
    this.fadeOut = false,
    this.fadeDuration = .4,
    this.padding = 0,
    this.radius = 0,
    this.borderWidth = 0,
    this.borderColor = 0xff000000,
    this.backgroundColor,
  });
  final Entrance? entrance;
  final bool fadeIn, fadeOut;
  Entrance? get entranceStyle => entrance ?? (fadeIn ? Entrance.fadeIn : null);
  final double fadeDuration, padding, radius, borderWidth;
  final int borderColor;
  final int? backgroundColor;
  static ImageElement? of(Graphic g) {
    final data = g.sourceJson[imageElementKey];
    return data is Map && rasterArtwork(g) != null
        ? ImageElement(
            entrance: Entrance.values
                .where((e) => e.name == data['entrance'])
                .firstOrNull,
            fadeIn: data['fadeIn'] == true,
            fadeOut: data['fadeOut'] == true,
            fadeDuration: number(data['fadeDuration'], .4).clamp(0, 60),
            padding: number(data['padding']).clamp(0, 1000),
            radius: number(data['radius']).clamp(0, 1000),
            borderWidth: number(data['borderWidth']).clamp(0, 100),
            borderColor: data['borderColor'] is int
                ? data['borderColor']
                : 0xff000000,
            backgroundColor: data['backgroundColor'] is int
                ? data['backgroundColor']
                : null,
          )
        : null;
  }

  Map<String, dynamic> toJson() => {
    if (entrance != null) 'entrance': entrance!.name,
    'fadeIn': fadeIn,
    'fadeOut': fadeOut,
    'fadeDuration': fadeDuration,
    'padding': padding,
    'radius': radius,
    'borderWidth': borderWidth,
    'borderColor': borderColor,
    'backgroundColor': backgroundColor,
  };
  // Legacy fadeOut/fadeDuration remain round-trippable only. Images now use
  // the same entrance progress and settled lifetime as every other graphic.
}
