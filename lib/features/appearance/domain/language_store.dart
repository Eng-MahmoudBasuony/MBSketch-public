abstract interface class LanguageStore {
  Future<String?> read();
  Future<void> write(String code);
}
