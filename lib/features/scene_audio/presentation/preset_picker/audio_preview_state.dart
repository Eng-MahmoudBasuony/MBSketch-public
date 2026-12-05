class AudioPreviewState {
  const AudioPreviewState({this.id, this.loading = false, this.error = false});
  final String? id;
  final bool loading, error;
}
