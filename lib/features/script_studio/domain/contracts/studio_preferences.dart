abstract interface class StudioPreferences {
  Future<Map<String, String>> read();
  Future<void> write(Map<String, String> choices);
}
