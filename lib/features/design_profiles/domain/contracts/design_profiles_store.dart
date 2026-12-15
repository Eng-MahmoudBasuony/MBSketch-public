import '../design_profile.dart';

abstract interface class DesignProfilesStore {
  Future<List<DesignProfile>> read();
  Future<void> write(List<DesignProfile> profiles);
}
