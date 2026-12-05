part of 'platform_export_cubit.dart';

class PlatformExportState {
  PlatformExportState({
    this.platforms = true,
    this.preparing = false,
    this.projection,
    Set<String> selected = const {},
    Map<String, String> preferred = const {},
  }) : selected = Set.unmodifiable(selected),
       preferred = Map.unmodifiable(preferred);
  final bool platforms, preparing;
  final PlatformExportProjection? projection;
  bool get canExport => !preparing && (projection?.canExport ?? false);
  bool get canPrepare => !preparing;
  PlatformExportState copyWith({
    bool? platforms,
    bool? preparing,
    Set<String>? selected,
    Map<String, String>? preferred,
    PlatformExportProjection? projection,
    bool clearProjection = false,
  }) => PlatformExportState(
    platforms: platforms ?? this.platforms,
    preparing: preparing ?? this.preparing,
    selected: selected ?? this.selected,
    preferred: preferred ?? this.preferred,
    projection: clearProjection ? null : projection ?? this.projection,
  );
  final Set<String> selected;
  final Map<String, String> preferred;
}
