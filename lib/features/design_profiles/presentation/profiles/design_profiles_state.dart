part of 'design_profiles_cubit.dart';

class DesignProfilesState {
  DesignProfilesState({
    Iterable<DesignProfile> profiles = const [],
    this.loading = false,
    this.loaded = false,
    this.saving = false,
    this.failed = false,
  }) : profiles = List.unmodifiable(profiles);
  final List<DesignProfile> profiles;
  final bool loading, loaded, saving, failed;
}
