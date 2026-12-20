import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/raster_artwork.dart';

/// Created only from validated images. Never decode an MCP-supplied path.
final class StoryboardReference {
  const StoryboardReference(this.name, this.png);
  static const kinds = {'reference', 'illustration'};
  final String name, png;

  Graphic place(
    double x,
    double y,
    double width,
    double height,
    double seconds,
  ) => Graphic(
    name: name,
    x: x,
    y: y,
    width: width,
    height: height,
    duration: seconds,
    sourceJson: {
      rasterArtworkKey: {'png': png},
    },
  );
}
