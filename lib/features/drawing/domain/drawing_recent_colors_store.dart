const drawingRecentColorLimit = 8;

abstract interface class DrawingRecentColorsStore {
  Future<List<int>> read();
  Future<void> write(List<int> colors);
}
