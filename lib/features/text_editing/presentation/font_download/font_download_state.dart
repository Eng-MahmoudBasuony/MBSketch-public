part of 'font_download_cubit.dart';

class FontDownloadState {
  const FontDownloadState({
    this.fonts = const [],
    this.saved = const {},
    this.busy,
    this.error,
    this.loading = true,
  });
  final List<DownloadableFont> fonts;
  final Set<String> saved;
  final String? busy, error;
  final bool loading;
  FontDownloadState copyWith({
    List<DownloadableFont>? fonts,
    Set<String>? saved,
    String? busy,
    String? error,
    bool? loading,
  }) => FontDownloadState(
    fonts: fonts ?? this.fonts,
    saved: saved ?? this.saved,
    busy: busy,
    error: error,
    loading: loading ?? this.loading,
  );
}
