part of 'font_download_cubit.dart';

class FontDownloadState {
  const FontDownloadState({
    this.fonts = const [],
    this.saved = const {},
    this.busy,
    this.catalogError,
    this.downloadError,
    this.loading = true,
  });
  final List<DownloadableFont> fonts;
  final Set<String> saved;
  final String? busy, catalogError, downloadError;
  String? get error => downloadError ?? catalogError;
  final bool loading;
  FontDownloadState copyWith({
    List<DownloadableFont>? fonts,
    Set<String>? saved,
    String? busy,
    bool clearBusy = false,
    String? catalogError,
    bool clearCatalogError = false,
    String? downloadError,
    bool clearDownloadError = false,
    bool? loading,
  }) => FontDownloadState(
    fonts: fonts ?? this.fonts,
    saved: saved ?? this.saved,
    busy: clearBusy ? null : busy ?? this.busy,
    catalogError: clearCatalogError ? null : catalogError ?? this.catalogError,
    downloadError: clearDownloadError
        ? null
        : downloadError ?? this.downloadError,
    loading: loading ?? this.loading,
  );
}
