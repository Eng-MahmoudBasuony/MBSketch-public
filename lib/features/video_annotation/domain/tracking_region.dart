/// Integer pixels in the oriented presentation frame, independent of editor zoom.
class TrackingRegion {
  TrackingRegion(this.x, this.y, this.width, this.height) {
    if (x < 0 ||
        y < 0 ||
        width < minimumExtent ||
        height < minimumExtent ||
        x + width > maximumCoordinate ||
        y + height > maximumCoordinate) {
      throw ArgumentError('Invalid tracking region.');
    }
  }
  static const minimumExtent = 8;
  // The native OpenCV rectangle ABI uses signed 32-bit coordinates.
  static const maximumCoordinate = 0x7fffffff;
  final int x, y, width, height;
  List<int> toCoordinates() => [x, y, width, height];
}
