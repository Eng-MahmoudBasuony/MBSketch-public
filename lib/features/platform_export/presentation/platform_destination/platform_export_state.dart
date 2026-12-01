part of 'platform_export_cubit.dart';

class PlatformExportState {
  PlatformExportState({
    this.platforms = true,
    this.preparing = false,
    Set<String> selected = const {},
    Map<String, String> preferred = const {},
  }) : selected = Set.unmodifiable(selected),
       preferred = Map.unmodifiable(preferred);
  final bool platforms, preparing;
  final Set<String> selected;
  final Map<String, String> preferred;
}
