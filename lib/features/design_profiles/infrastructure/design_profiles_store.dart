import '../domain/design_profile.dart';
export 'design_profiles_store_stub.dart'
    if (dart.library.io) 'design_profiles_store_io.dart';

abstract interface class DesignProfilesStore {
  Future<List<DesignProfile>> read();
  Future<void> write(List<DesignProfile> profiles);
}
