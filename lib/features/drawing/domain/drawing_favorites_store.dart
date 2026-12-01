abstract interface class DrawingFavoritesStore {
  Future<List<String>> read();
  Future<void> write(List<String> tools);
}
